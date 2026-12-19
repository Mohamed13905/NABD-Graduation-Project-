using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Domain.Common;

namespace Nabd.Application;

/// <summary>Checks every request before its handler runs. The API turns the exception into a 400 response.</summary>
public sealed class ValidationBehavior<TRequest, TResponse>(IEnumerable<IValidator<TRequest>> validators) : IPipelineBehavior<TRequest, TResponse>
    where TRequest : notnull
{
    public async Task<TResponse> Handle(TRequest request, RequestHandlerDelegate<TResponse> next, CancellationToken cancellationToken)
    {
        var failures = validators.Select(v => v.Validate(request)).SelectMany(r => r.Errors).ToList();
        return failures.Count > 0 ? throw new ValidationException(failures) : await next(cancellationToken);
    }
}

/// <summary>
/// Marks a command that is safe to run again when another request changed or added the same row first.
/// It keeps parallel password or code guesses from getting past the attempt limits, and two patients from booking one time.
/// </summary>
public interface IRetryOnConflict;

public sealed class RetryBehavior<TRequest, TResponse>(INabdDb db) : IPipelineBehavior<TRequest, TResponse> where TRequest : notnull
{
    private const int MaxTries = 5;

    public async Task<TResponse> Handle(TRequest request, RequestHandlerDelegate<TResponse> next, CancellationToken cancellationToken)
    {
        for (var attempt = 1; ; attempt++)
        {
            try
            {
                return await next(cancellationToken);
            }
            catch (DbUpdateException e) when (request is IRetryOnConflict && attempt < MaxTries && (e is DbUpdateConcurrencyException || db.LostRace(e)))
            {
                db.ChangeTracker.Clear();
            }
        }
    }
}

internal static class ValidationRules
{
    /// <summary>Uses a domain factory as the rule, so the limits are written once.</summary>
    public static IRuleBuilderOptionsConditions<T, TValue> Creates<T, TValue, TResult>(this IRuleBuilder<T, TValue> rule, Func<TValue, Result<TResult>> create) =>
        rule.Custom((value, context) =>
        {
            var result = create(value);
            if (result.IsFailure) context.AddFailure(result.Error.Message);
        });

    /// <summary>Checks a pair of English and Arabic fields. One of the two is enough.</summary>
    public static void RequireText<T>(this AbstractValidator<T> validator, string field, Func<T, string?> en, Func<T, string?> ar, int maxLength) =>
        validator.RuleFor(x => x).Custom((x, context) =>
        {
            if (LocalizedText.Create(en(x), ar(x)).IsFailure) context.AddFailure(field + "Ar", "Enter the text in Arabic or English.");
            if (en(x)?.Trim().Length > maxLength) context.AddFailure(field + "En", $"Use at most {maxLength} characters.");
            if (ar(x)?.Trim().Length > maxLength) context.AddFailure(field + "Ar", $"Use at most {maxLength} characters.");
        });

    public static IRuleBuilderOptions<T, string> StrongPassword<T>(this IRuleBuilder<T, string> rule) =>
        rule.Must(p => p is { Length: >= 8 and <= 128 } && p.Any(char.IsLetter) && p.Any(char.IsDigit))
            .WithMessage("Use 8 to 128 characters, with a letter and a number.");

    public static LocalizedText Text(string? en, string? ar) => LocalizedText.Create(en, ar).Value;
}
