using Microsoft.EntityFrameworkCore;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;

namespace Nabd.Application.Auth;

/// <summary>
/// Creates and checks email codes. A code works only with the challenge id returned to the person who asked for it.
/// Without that, an attacker could sign up with someone else's address and let the owner confirm it for them.
/// </summary>
public sealed class OtpService(INabdDb db, ITokenService tokens, IEmailQueue emails, TimeProvider clock)
{
    private DateTime Now => clock.GetUtcNow().UtcDateTime;

    /// <summary>Looks like a real challenge, for addresses that get no code.</summary>
    public static Guid FakeChallenge() => SequentialGuid.NewGuid();

    public async Task<bool> CanSendAsync(Guid userId, OtpPurpose purpose, CancellationToken ct)
    {
        var since = Now.AddHours(-1);
        var sent = await db.OtpCodes.Where(o => o.UserId == userId && o.Purpose == purpose && o.SentAt > since).SumAsync(o => o.SendCount, ct);
        return sent < OtpCode.MaxSendsPerHour;
    }

    /// <summary>Replaces any earlier code. The caller saves, then sends the returned message.</summary>
    public async Task<(Guid ChallengeId, EmailMessage Email)> IssueAsync(User user, OtpPurpose purpose, CancellationToken ct)
    {
        foreach (var old in await db.OtpCodes.Where(o => o.UserId == user.Id && o.Purpose == purpose && o.ConsumedAt == null).ToListAsync(ct))
            old.Invalidate(Now);
        var code = tokens.CreateOtp();
        var otp = OtpCode.Issue(user.Id, purpose, tokens.HashOtp(user.Id, purpose, code), Now);
        db.OtpCodes.Add(otp);
        return (otp.Id, EmailTexts.Code(user.Email, purpose, code));
    }

    public async Task ResendAsync(Guid challengeId, CancellationToken ct)
    {
        var otp = await db.OtpCodes.FirstOrDefaultAsync(o => o.Id == challengeId, ct);
        if (otp is null || !await CanSendAsync(otp.UserId, otp.Purpose, ct)) return;
        var user = await db.Users.SingleAsync(u => u.Id == otp.UserId, ct);
        // A sign-up for an address that already has an account must stay silent.
        if (otp.Purpose == OtpPurpose.EmailConfirmation && (user.IsEmailConfirmed || user.Role != UserRole.Patient)) return;
        var code = tokens.CreateOtp();
        if (!otp.TryRenew(tokens.HashOtp(user.Id, otp.Purpose, code), Now)) return;
        await db.SaveChangesAsync(ct);
        emails.Enqueue(EmailTexts.Code(user.Email, otp.Purpose, code));
    }

    /// <summary>Saves a wrong guess at once, so it always counts. On success the caller saves, so the code is used up together with what it allowed.</summary>
    public async Task<Result<User>> VerifyAsync(Guid challengeId, OtpPurpose purpose, string code, CancellationToken ct)
    {
        var otp = await db.OtpCodes.FirstOrDefaultAsync(o => o.Id == challengeId && o.Purpose == purpose, ct);
        if (otp is null) return Error.Validation("otp.invalid", "The code is incorrect or has expired.");
        var result = otp.Verify(hash => hash == tokens.HashOtp(otp.UserId, purpose, code), Now);
        if (result.IsSuccess) return await db.Users.SingleAsync(u => u.Id == otp.UserId, ct);
        await db.SaveChangesAsync(ct);
        return result.Error;
    }
}

internal static class EmailTexts
{
    public static EmailMessage Code(Email to, OtpPurpose purpose, string code)
    {
        var (ar, en) = purpose switch
        {
            OtpPurpose.EmailConfirmation => ("رمز تأكيد بريدك الإلكتروني", "Your email confirmation code"),
            OtpPurpose.PasswordReset => ("رمز تغيير كلمة المرور", "Your password reset code"),
            OtpPurpose.Login => ("رمز تسجيل الدخول", "Your sign-in code"),
            _ => throw new ArgumentOutOfRangeException(nameof(purpose)),
        };
        return new(to.Value, $"NABD نبض: {en}",
            $"{ar}:\n{code}\nينتهي الرمز خلال 10 دقائق. لا تشاركه مع أحد. إذا لم تطلبه، تجاهل هذه الرسالة.\n\n"
            + $"{en}:\n{code}\nIt expires in 10 minutes. Do not share it with anyone. If you did not ask for it, ignore this email.\n",
            EmailTemplates.Code(ar, en, code));
    }

    public static EmailMessage AccountExists(Email to) => new(to.Value, "NABD نبض: You already have an account",
        "حاول شخص إنشاء حساب بهذا البريد، ولديك حساب بالفعل. إذا كنت أنت، سجّل الدخول أو اختر «نسيت كلمة المرور».\n\n"
        + "Someone tried to create an account with this email, but you already have one. If it was you, sign in or choose \"Forgot password\".\n",
        EmailTemplates.AccountExists());

    public static EmailMessage Invitation(Email to) => new(to.Value, "NABD نبض: Your staff account",
        "تم إنشاء حساب لك على نبض. افتح صفحة تسجيل الدخول واختر «نسيت كلمة المرور» لتعيين كلمة المرور.\n\n"
        + "A NABD account was created for you. Open the sign-in page and choose \"Forgot password\" to set your password.\n",
        EmailTemplates.Invitation());
}
