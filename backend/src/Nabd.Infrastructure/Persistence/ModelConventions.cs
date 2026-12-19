using System.Linq.Expressions;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Microsoft.EntityFrameworkCore.Storage.ValueConversion;
using Nabd.Domain.Common;
using Nabd.Domain.Tenants;

namespace Nabd.Infrastructure.Persistence;

/// <summary>Mapping rules shared by all entities.</summary>
internal static class ModelConventions
{
    public static void Configure(ModelConfigurationBuilder builder)
    {
        builder.Properties<DateTime>().HaveConversion<UtcConverter>();
        builder.Properties<Email>().HaveConversion<EmailConverter>().HaveMaxLength(Email.MaxLength);
        builder.Properties<PhoneNumber>().HaveConversion<PhoneConverter>().HaveMaxLength(PhoneNumber.MaxLength);

        // Value types live in their owner's row and never get a table.
        builder.ComplexProperties<LocalizedText>();
        builder.ComplexProperties<Money>();
        builder.ComplexProperties<Branding>();

        // Every enum is stored as snake_case text, the same form the API uses.
        foreach (var type in typeof(Entity).Assembly.GetTypes().Where(t => t.IsEnum && t.IsPublic).Append(typeof(DayOfWeek)))
            builder.Properties(type).HaveConversion(typeof(SnakeCaseEnumConverter<>).MakeGenericType(type)).HaveMaxLength(32).AreUnicode(false);
    }

    public static void ApplyToEntities(ModelBuilder builder)
    {
        foreach (var type in builder.Model.GetEntityTypes().Where(t => !t.IsOwned()).ToList())
        {
            var entity = builder.Entity(type.ClrType);
            if (type.ClrType.IsAssignableTo(typeof(Entity)))
                // Ids come from the domain. Without this, EF would treat new children of a loaded parent as existing rows.
                entity.Property(nameof(Entity.Id)).ValueGeneratedNever();
            if (type.ClrType.IsAssignableTo(typeof(AggregateRoot)))
            {
                entity.Ignore(nameof(AggregateRoot.DomainEvents));
                entity.Property(nameof(AggregateRoot.RowVersion)).IsRowVersion();
            }

            if (type.ClrType.IsAssignableTo(typeof(ITenantScoped)))
                entity.HasOne(typeof(Tenant)).WithMany().HasForeignKey(nameof(ITenantScoped.TenantId)).OnDelete(DeleteBehavior.Restrict);
        }
    }

    /// <summary>
    /// Links to a row of the same clinic. The clinic is part of the key, so the database itself refuses a link to another clinic's row.
    /// </summary>
    public static void BelongsTo<TPrincipal>(this EntityTypeBuilder builder, string foreignKey) where TPrincipal : Entity, ITenantScoped =>
        builder.HasOne(typeof(TPrincipal)).WithMany()
            .HasForeignKey(nameof(ITenantScoped.TenantId), foreignKey)
            .HasPrincipalKey(nameof(ITenantScoped.TenantId), nameof(Entity.Id))
            .OnDelete(DeleteBehavior.Restrict);

    public static void HasText<T>(this EntityTypeBuilder<T> builder, Expression<Func<T, LocalizedText?>> property, int maxLength) where T : class =>
        builder.ComplexProperty(property!, text =>
        {
            text.IsRequired();
            text.Property(t => t!.En).HasMaxLength(maxLength);
            text.Property(t => t!.Ar).HasMaxLength(maxLength);
        });

    public static void HasMoney<T>(this EntityTypeBuilder<T> builder, Expression<Func<T, Money?>> property) where T : class =>
        builder.ComplexProperty(property!, money =>
        {
            money.IsRequired();
            money.Property(m => m!.Amount).HasPrecision(12, 2);
            money.Property(m => m!.Currency).HasMaxLength(3).IsUnicode(false).IsFixedLength();
        });

    private sealed class UtcConverter() : ValueConverter<DateTime, DateTime>(
        v => v.Kind == DateTimeKind.Local ? v.ToUniversalTime() : v,
        v => DateTime.SpecifyKind(v, DateTimeKind.Utc));

    private sealed class EmailConverter() : ValueConverter<Email, string>(v => v.Value, v => Email.Create(v).Value);
    private sealed class PhoneConverter() : ValueConverter<PhoneNumber, string>(v => v.Value, v => PhoneNumber.Create(v).Value);
}

internal sealed class SnakeCaseEnumConverter<TEnum>() : ValueConverter<TEnum, string>(v => ToText(v), v => FromText(v)) where TEnum : struct, Enum
{
    private static readonly Dictionary<TEnum, string> Names =
        Enum.GetValues<TEnum>().ToDictionary(v => v, v => JsonNamingPolicy.SnakeCaseLower.ConvertName(v.ToString()));
    private static readonly Dictionary<string, TEnum> Values = Names.ToDictionary(p => p.Value, p => p.Key);

    private static string ToText(TEnum value) => Names[value];
    private static TEnum FromText(string value) => Values[value];
}
