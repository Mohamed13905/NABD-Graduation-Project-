namespace Nabd.Domain.Identity;

/// <summary>PlatformAdmin manages clinics. Every other role works inside one clinic.</summary>
public enum UserRole { Patient, Doctor, Admin, PlatformAdmin }

public sealed class User : TenantAggregate
{
    public const int MaxFailedLogins = 5;
    public static readonly TimeSpan LockoutTime = TimeSpan.FromMinutes(15);

    private User() { }

    public Email Email { get; private set; } = null!;
    public LocalizedText DisplayName { get; private set; } = null!;
    public string PasswordHash { get; private set; } = null!;
    public UserRole Role { get; private set; }
    public bool IsEmailConfirmed { get; private set; }
    public bool IsActive { get; private set; } = true;
    public int FailedLogins { get; private set; }
    public DateTime? LockedUntil { get; private set; }
    public DateTime? LastLoginAt { get; private set; }

    /// <summary>Included in access tokens. Changing it makes all earlier tokens invalid.</summary>
    public Guid SecurityStamp { get; private set; } = Guid.NewGuid();

    public static User Register(Email email, LocalizedText displayName, string passwordHash, UserRole role) =>
        new() { Email = email, DisplayName = displayName, PasswordHash = passwordHash, Role = role };

    public void ConfirmEmail() => IsEmailConfirmed = true;
    public void Rename(LocalizedText displayName) => DisplayName = displayName;

    public Result CanSignIn(DateTime now)
    {
        if (!IsActive) return Error.Forbidden("user.inactive", "This account is not active.");
        if (LockedUntil > now) return Error.Forbidden("user.locked", "Too many attempts. Try again later.");
        if (!IsEmailConfirmed) return Error.Forbidden("user.email_unconfirmed", "Confirm your email first.");
        return Result.Success();
    }

    public void RecordFailedLogin(DateTime now)
    {
        if (++FailedLogins < MaxFailedLogins) return;
        LockedUntil = now + LockoutTime;
        FailedLogins = 0;
    }

    public void RecordLogin(DateTime now) => (FailedLogins, LockedUntil, LastLoginAt) = (0, null, now);

    public void ChangePassword(string passwordHash)
    {
        PasswordHash = passwordHash;
        (FailedLogins, LockedUntil) = (0, null);
        SecurityStamp = Guid.NewGuid();
    }

    public void SetActive(bool isActive)
    {
        IsActive = isActive;
        if (!isActive) SecurityStamp = Guid.NewGuid();
    }
}

/// <summary>Only a hash is stored. Using a token twice means it was stolen, so its whole family is revoked.</summary>
public sealed class RefreshToken : TenantEntity
{
    private RefreshToken() { }

    public Guid UserId { get; private set; }
    public Guid FamilyId { get; private set; }
    public string TokenHash { get; private set; } = null!;

    /// <summary>The user's stamp when they signed in. A new password changes the stamp and ends every session.</summary>
    public Guid SecurityStamp { get; private set; }
    public DateTime ExpiresAt { get; private set; }
    public DateTime? RevokedAt { get; private set; }
    public Guid? ReplacedById { get; private set; }

    public bool IsUsable(DateTime now) => RevokedAt is null && ExpiresAt > now;

    public static RefreshToken Issue(User user, string tokenHash, DateTime expiresAt) =>
        new() { UserId = user.Id, SecurityStamp = user.SecurityStamp, FamilyId = SequentialGuid.NewGuid(), TokenHash = tokenHash, ExpiresAt = expiresAt };

    public Result<RefreshToken> Rotate(string newTokenHash, DateTime expiresAt, DateTime now)
    {
        if (!IsUsable(now)) return Error.Unauthorized("token.invalid", "Sign in again.");
        var next = new RefreshToken { UserId = UserId, SecurityStamp = SecurityStamp, FamilyId = FamilyId, TokenHash = newTokenHash, ExpiresAt = expiresAt };
        (RevokedAt, ReplacedById) = (now, next.Id);
        return next;
    }

    public void Revoke(DateTime now) => RevokedAt ??= now;
}

public enum OtpPurpose { EmailConfirmation, PasswordReset, Login }

/// <summary>A one-time code sent by email. Only a hash is stored.</summary>
public sealed class OtpCode : TenantAggregate
{
    public const int MaxAttempts = 5;
    public const int MaxSendsPerHour = 5;
    public static readonly TimeSpan Lifetime = TimeSpan.FromMinutes(10);
    public static readonly TimeSpan ResendDelay = TimeSpan.FromSeconds(60);

    private OtpCode() { }

    public Guid UserId { get; private set; }
    public OtpPurpose Purpose { get; private set; }
    public string CodeHash { get; private set; } = null!;
    public DateTime SentAt { get; private set; }
    public DateTime ExpiresAt { get; private set; }
    public int SendCount { get; private set; } = 1;
    public int Attempts { get; private set; }
    public DateTime? ConsumedAt { get; private set; }

    public static OtpCode Issue(Guid userId, OtpPurpose purpose, string codeHash, DateTime now) =>
        new() { UserId = userId, Purpose = purpose, CodeHash = codeHash, SentAt = now, ExpiresAt = now + Lifetime };

    /// <summary>Replaces the code but keeps the id, so the same page stays valid. False while it is too early or the code was used.</summary>
    public bool TryRenew(string codeHash, DateTime now)
    {
        if (ConsumedAt is not null || now < SentAt + ResendDelay) return false;
        (CodeHash, SentAt, ExpiresAt, Attempts) = (codeHash, now, now + Lifetime, 0);
        SendCount++;
        return true;
    }

    /// <summary>Every wrong guess counts and must be saved. The answer is the same for wrong, used and expired codes.</summary>
    public Result Verify(Func<string, bool> matches, DateTime now)
    {
        if (ConsumedAt is null && now < ExpiresAt && Attempts < MaxAttempts)
        {
            Attempts++;
            if (matches(CodeHash))
            {
                ConsumedAt = now;
                return Result.Success();
            }
        }

        return Error.Validation("otp.invalid", "The code is incorrect or has expired.");
    }

    /// <summary>Cancels the code when a newer one is sent.</summary>
    public void Invalidate(DateTime now) => ConsumedAt ??= now;
}
