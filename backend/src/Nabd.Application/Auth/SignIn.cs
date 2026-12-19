using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;

namespace Nabd.Application.Auth;

/// <summary>The API puts the refresh token in a cookie that scripts cannot read. It is never part of a response body.</summary>
public sealed record Session(AccessToken Access, NewRefreshToken Refresh, Me User);

/// <summary>Creates tokens for a user who has just proved who they are. The caller saves.</summary>
public sealed class SessionService(INabdDb db, ITokenService tokens, TimeProvider clock)
{
    public async Task<Result<Session>> StartAsync(User user, CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        var allowed = user.CanSignIn(now);
        if (allowed.IsFailure) return allowed.Error;
        user.RecordLogin(now);
        var refresh = tokens.CreateRefreshToken();
        db.RefreshTokens.Add(RefreshToken.Issue(user, refresh.Hash, refresh.ExpiresAt));
        return new Session(tokens.CreateAccessToken(user), refresh, await Me.ForAsync(user, db, ct));
    }
}

public sealed record LoginCommand(string Email, string Password) : IRequest<Result<Session>>, IRetryOnConflict;

public sealed class LoginHandler(INabdDb db, IPasswordService passwords, SessionService sessions, TimeProvider clock) : IRequestHandler<LoginCommand, Result<Session>>
{
    /// <summary>One answer for an unknown address, a wrong password and a locked account, so none of them can be told apart.</summary>
    private static readonly Error Refused = Error.Unauthorized("auth.invalid",
        "The email or password is incorrect, or there were too many attempts. Wait 15 minutes or reset your password.");

    public async Task<Result<Session>> Handle(LoginCommand c, CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        var email = Email.Create(c.Email);
        var user = email.IsSuccess ? await db.Users.FirstOrDefaultAsync(u => u.Email == email.Value, ct) : null;
        var correct = passwords.Verify(user?.PasswordHash, c.Password ?? "");
        if (user is null || user.LockedUntil > now) return Refused;
        if (!correct)
        {
            user.RecordFailedLogin(now);
            await db.SaveChangesAsync(ct);
            return Refused;
        }

        var session = await sessions.StartAsync(user, ct);
        if (session.IsSuccess) await db.SaveChangesAsync(ct);
        return session;
    }
}

/// <summary>Sends a code for signing in without a password, or for choosing a new one.</summary>
public sealed record RequestCodeCommand(string Email, OtpPurpose Purpose) : IRequest<Result<Challenge>>;

public sealed class RequestCodeValidator : AbstractValidator<RequestCodeCommand>
{
    public RequestCodeValidator() => RuleFor(x => x.Email).Creates(Email.Create);
}

public sealed class RequestCodeHandler(INabdDb db, OtpService otps, IEmailQueue emails) : IRequestHandler<RequestCodeCommand, Result<Challenge>>
{
    public async Task<Result<Challenge>> Handle(RequestCodeCommand c, CancellationToken ct)
    {
        var email = Email.Create(c.Email).Value;
        var user = await db.Users.FirstOrDefaultAsync(u => u.Email == email && u.IsActive, ct);
        // A reset code also proves the address, so invited staff can use it before confirming. A sign-in code needs a confirmed address.
        var allowed = user is not null && (user.IsEmailConfirmed || c.Purpose == OtpPurpose.PasswordReset);
        if (!allowed || !await otps.CanSendAsync(user!.Id, c.Purpose, ct)) return new Challenge(OtpService.FakeChallenge());
        var (id, message) = await otps.IssueAsync(user, c.Purpose, ct);
        await db.SaveChangesAsync(ct);
        emails.Enqueue(message);
        return new Challenge(id);
    }
}

public sealed record CodeLoginCommand(Guid ChallengeId, string Code) : IRequest<Result<Session>>, IRetryOnConflict;

public sealed class CodeLoginHandler(INabdDb db, OtpService otps, SessionService sessions) : IRequestHandler<CodeLoginCommand, Result<Session>>
{
    public async Task<Result<Session>> Handle(CodeLoginCommand c, CancellationToken ct)
    {
        var user = await otps.VerifyAsync(c.ChallengeId, OtpPurpose.Login, c.Code, ct);
        if (user.IsFailure) return user.Error;
        var session = await sessions.StartAsync(user.Value, ct);
        if (session.IsSuccess) await db.SaveChangesAsync(ct);
        return session;
    }
}

/// <summary>Ends every open session of the account.</summary>
public sealed record ResetPasswordCommand(Guid ChallengeId, string Code, string NewPassword) : IRequest<Result>, IRetryOnConflict;

public sealed class ResetPasswordValidator : AbstractValidator<ResetPasswordCommand>
{
    public ResetPasswordValidator() => RuleFor(x => x.NewPassword).StrongPassword();
}

public sealed class ResetPasswordHandler(INabdDb db, OtpService otps, IPasswordService passwords) : IRequestHandler<ResetPasswordCommand, Result>
{
    public async Task<Result> Handle(ResetPasswordCommand c, CancellationToken ct)
    {
        var user = await otps.VerifyAsync(c.ChallengeId, OtpPurpose.PasswordReset, c.Code, ct);
        if (user.IsFailure) return user.Error;
        user.Value.ChangePassword(passwords.Hash(c.NewPassword));
        user.Value.ConfirmEmail();
        await db.SaveChangesAsync(ct);
        return Result.Success();
    }
}

public sealed record RefreshCommand(string? RefreshToken) : IRequest<Result<Session>>, IRetryOnConflict;

public sealed class RefreshHandler(INabdDb db, ITokenService tokens, TimeProvider clock) : IRequestHandler<RefreshCommand, Result<Session>>
{
    /// <summary>Two browser tabs may refresh together. Within this time the slower one is told to try again with the new cookie.</summary>
    private static readonly TimeSpan Grace = TimeSpan.FromSeconds(10);
    private static readonly Error SignInAgain = Error.Unauthorized("token.invalid", "Sign in again.");

    public async Task<Result<Session>> Handle(RefreshCommand c, CancellationToken ct)
    {
        if (string.IsNullOrEmpty(c.RefreshToken)) return SignInAgain;
        var now = clock.GetUtcNow().UtcDateTime;
        var hash = tokens.HashRefreshToken(c.RefreshToken);
        var token = await db.RefreshTokens.FirstOrDefaultAsync(t => t.TokenHash == hash, ct);
        if (token is null) return SignInAgain;

        if (token is { RevokedAt: { } revoked, ReplacedById: not null })
        {
            if (now - revoked < Grace) return Error.Conflict("token.already_rotated", "Try again.");
            // An old token came back, so someone copied it. End the whole session for both sides.
            foreach (var t in await db.RefreshTokens.Where(t => t.FamilyId == token.FamilyId && t.RevokedAt == null).ToListAsync(ct)) t.Revoke(now);
            await db.SaveChangesAsync(ct);
            return SignInAgain;
        }

        var user = await db.Users.SingleAsync(u => u.Id == token.UserId, ct);
        if (!user.IsActive || user.SecurityStamp != token.SecurityStamp) return SignInAgain;
        var next = tokens.CreateRefreshToken();
        var rotated = token.Rotate(next.Hash, next.ExpiresAt, now);
        if (rotated.IsFailure) return rotated.Error;
        db.RefreshTokens.Add(rotated.Value);
        await db.SaveChangesAsync(ct);
        return new Session(tokens.CreateAccessToken(user), next, await Me.ForAsync(user, db, ct));
    }
}

/// <summary>Ends this session only. Other devices stay signed in.</summary>
public sealed record LogoutCommand(string? RefreshToken) : IRequest<Result>, IRetryOnConflict;

public sealed class LogoutHandler(INabdDb db, ITokenService tokens, TimeProvider clock) : IRequestHandler<LogoutCommand, Result>
{
    public async Task<Result> Handle(LogoutCommand c, CancellationToken ct)
    {
        if (string.IsNullOrEmpty(c.RefreshToken)) return Result.Success();
        var hash = tokens.HashRefreshToken(c.RefreshToken);
        var family = await db.RefreshTokens.Where(t => t.TokenHash == hash).Select(t => (Guid?)t.FamilyId).FirstOrDefaultAsync(ct);
        foreach (var t in await db.RefreshTokens.Where(t => t.FamilyId == family && t.RevokedAt == null).ToListAsync(ct)) t.Revoke(clock.GetUtcNow().UtcDateTime);
        await db.SaveChangesAsync(ct);
        return Result.Success();
    }
}
