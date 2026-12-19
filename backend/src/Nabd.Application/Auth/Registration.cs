using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;

namespace Nabd.Application.Auth;

/// <summary>Send this id back with the code from the email.</summary>
public sealed record Challenge(Guid ChallengeId);

/// <summary>Creates a patient account. The answer is the same whether or not the address already has one.</summary>
public sealed record RegisterCommand(string? NameEn, string? NameAr, string Email, string Password, DateOnly DateOfBirth, Gender Gender) : IRequest<Result<Challenge>>;

public sealed class RegisterValidator : AbstractValidator<RegisterCommand>
{
    public RegisterValidator(TimeProvider clock)
    {
        this.RequireText("name", x => x.NameEn, x => x.NameAr, TextLength.Short);
        RuleFor(x => x.Email).Creates(Email.Create);
        RuleFor(x => x.Password).StrongPassword();
        RuleFor(x => x.Gender).IsInEnum();
        var today = DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime);
        RuleFor(x => x.DateOfBirth).Must(d => d <= today && d > today.AddYears(-130)).WithMessage("Enter a valid date of birth.");
    }
}

public sealed class RegisterHandler(INabdDb db, IPasswordService passwords, OtpService otps, IEmailQueue emails, TimeProvider clock)
    : IRequestHandler<RegisterCommand, Result<Challenge>>
{
    public async Task<Result<Challenge>> Handle(RegisterCommand c, CancellationToken ct)
    {
        var email = Email.Create(c.Email).Value;
        var name = ValidationRules.Text(c.NameEn, c.NameAr);
        var hash = passwords.Hash(c.Password);
        var today = DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime);

        var user = await db.Users.FirstOrDefaultAsync(u => u.Email == email, ct);
        if (user is not null && !await otps.CanSendAsync(user.Id, OtpPurpose.EmailConfirmation, ct)) return new Challenge(OtpService.FakeChallenge());

        // A staff invitation that is not used yet counts as an existing account: signing up must not take it over.
        var exists = user is not null && (user.IsEmailConfirmed || user.Role != UserRole.Patient);
        if (user is null)
        {
            user = User.Register(email, name, hash, UserRole.Patient);
            var patient = Patient.Create(user.Id, name, c.DateOfBirth, c.Gender, today);
            if (patient.IsFailure) return patient.Error;
            db.Users.Add(user);
            db.Patients.Add(patient.Value);
        }
        else if (!exists)
        {
            user.Rename(name);
            user.ChangePassword(hash);
            var patient = await db.Patients.SingleAsync(p => p.UserId == user.Id, ct);
            var replaced = patient.ReplaceRegistration(name, c.DateOfBirth, c.Gender, today);
            if (replaced.IsFailure) return replaced.Error;
        }

        var (id, codeEmail) = await otps.IssueAsync(user, OtpPurpose.EmailConfirmation, ct);
        await db.SaveChangesAsync(ct);
        emails.Enqueue(exists ? EmailTexts.AccountExists(email) : codeEmail);
        return new Challenge(id);
    }
}

public sealed record VerifyEmailCommand(Guid ChallengeId, string Code) : IRequest<Result<Session>>, IRetryOnConflict;

public sealed class VerifyEmailHandler(INabdDb db, OtpService otps, SessionService sessions) : IRequestHandler<VerifyEmailCommand, Result<Session>>
{
    public async Task<Result<Session>> Handle(VerifyEmailCommand c, CancellationToken ct)
    {
        var user = await otps.VerifyAsync(c.ChallengeId, OtpPurpose.EmailConfirmation, c.Code, ct);
        if (user.IsFailure) return user.Error;
        if (user.Value.IsEmailConfirmed || user.Value.Role != UserRole.Patient) return Error.Validation("otp.invalid", "The code is incorrect or has expired.");
        user.Value.ConfirmEmail();
        var session = await sessions.StartAsync(user.Value, ct);
        if (session.IsSuccess) await db.SaveChangesAsync(ct);
        return session;
    }
}

/// <summary>Always succeeds. It sends nothing when the id is unknown, it is too early, or the hourly limit is reached.</summary>
public sealed record ResendCodeCommand(Guid ChallengeId) : IRequest<Result>, IRetryOnConflict;

public sealed class ResendCodeHandler(OtpService otps) : IRequestHandler<ResendCodeCommand, Result>
{
    public async Task<Result> Handle(ResendCodeCommand c, CancellationToken ct)
    {
        await otps.ResendAsync(c.ChallengeId, ct);
        return Result.Success();
    }
}
