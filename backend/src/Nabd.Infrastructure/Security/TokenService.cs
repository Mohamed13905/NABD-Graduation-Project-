using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;
using Nabd.Application;
using Nabd.Domain.Identity;

namespace Nabd.Infrastructure.Security;

public sealed class JwtSettings
{
    [Required, MinLength(32, ErrorMessage = "Set Jwt:SigningKey to at least 32 random characters. See backend/README.md.")]
    public string SigningKey { get; init; } = "";
    [Required] public string Issuer { get; init; } = "nabd";
    [Required] public string Audience { get; init; } = "nabd";
    [Range(1, 60)] public int AccessTokenMinutes { get; init; } = 15;
    [Range(1, 90)] public int RefreshTokenDays { get; init; } = 14;

    public SymmetricSecurityKey Key => new(Encoding.UTF8.GetBytes(SigningKey));
}

public static class NabdClaims
{
    public const string UserId = "sub";
    public const string Tenant = "tid";
    public const string Role = "role";
    public const string Stamp = "stamp";
}

public sealed class TokenService(IOptions<JwtSettings> options, TimeProvider clock) : ITokenService
{
    private readonly JwtSettings _settings = options.Value;

    // Separate from the signing key itself, although both come from one secret.
    private readonly byte[] _otpKey = HKDF.DeriveKey(HashAlgorithmName.SHA256, Encoding.UTF8.GetBytes(options.Value.SigningKey), 32, info: "nabd-otp"u8.ToArray());

    public AccessToken CreateAccessToken(User user)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        var expires = now.AddMinutes(_settings.AccessTokenMinutes);
        var token = new JsonWebTokenHandler().CreateToken(new SecurityTokenDescriptor
        {
            Issuer = _settings.Issuer,
            Audience = _settings.Audience,
            IssuedAt = now,
            NotBefore = now,
            Expires = expires,
            SigningCredentials = new(_settings.Key, SecurityAlgorithms.HmacSha256),
            Subject = new ClaimsIdentity(new Claim[]
            {
                new(NabdClaims.UserId, user.Id.ToString()),
                new(NabdClaims.Tenant, user.TenantId.ToString()),
                new(NabdClaims.Role, user.Role.ToString()),
                new(NabdClaims.Stamp, user.SecurityStamp.ToString()),
            }),
        });
        return new(token, expires);
    }

    public NewRefreshToken CreateRefreshToken()
    {
        var value = Base64UrlEncoder.Encode(RandomNumberGenerator.GetBytes(32));
        return new(value, HashRefreshToken(value), clock.GetUtcNow().UtcDateTime.AddDays(_settings.RefreshTokenDays));
    }

    public string HashRefreshToken(string value) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(value)));

    public string CreateOtp() => RandomNumberGenerator.GetInt32(1_000_000).ToString("D6");

    public string HashOtp(Guid userId, OtpPurpose purpose, string code) =>
        Convert.ToHexString(HMACSHA256.HashData(_otpKey, Encoding.UTF8.GetBytes($"{userId:N}|{purpose}|{code}")));
}

public sealed class PasswordService : IPasswordService
{
    private static readonly object NoUser = new();
    private readonly PasswordHasher<object> _hasher = new(Options.Create(new PasswordHasherOptions { IterationCount = 210_000 }));
    private readonly Lazy<string> _unknown;

    public PasswordService() => _unknown = new(() => Hash(Guid.NewGuid().ToString()));

    public string Hash(string password) => _hasher.HashPassword(NoUser, password);

    public bool Verify(string? hash, string password) =>
        _hasher.VerifyHashedPassword(NoUser, hash ?? _unknown.Value, password) != PasswordVerificationResult.Failed && hash is not null;
}
