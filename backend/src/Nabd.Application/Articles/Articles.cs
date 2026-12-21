using System.Text.RegularExpressions;
using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Conversations;
using Nabd.Domain.Common;
using Nabd.Domain.Doctors;
using Nabd.Domain.Engagement;
using Nabd.Domain.Records;

namespace Nabd.Application.Articles;

/// <summary>An article. Without a specialty it is general preventive care. The cover address is relative to the API.</summary>
public sealed record ArticleDto(
    Guid Id, string? SpecialtyKey, Guid AuthorDoctorId, string AuthorNameEn, string AuthorNameAr,
    string TitleEn, string TitleAr, string BodyEn, string BodyAr, DateTime PublishedAt, string? CoverUrl);

internal static class ArticleRules
{
    public static readonly Error NotFound = Error.NotFound("article.not_found", "Article not found.");
}

/// <summary>Published articles, newest first, for everyone. A specialty key narrows them.</summary>
public sealed record ListArticlesQuery(string? SpecialtyKey) : IRequest<Result<ArticleDto[]>>;

/// <summary>
/// A doctor publishes or edits their own article. The specialty is one of theirs, or none for preventive care.
/// Cover is a data: address of a JPG, PNG or WebP image to set a new cover; anything else keeps the current one.
/// </summary>
public sealed record SaveArticleCommand(
    Guid? Id, string? SpecialtyKey, string? TitleEn, string? TitleAr, string? BodyEn, string? BodyAr, string? Cover) : IRequest<Result<ArticleDto>>;

public sealed record DeleteArticleCommand(Guid Id) : IRequest<Result>;

/// <summary>A cover image. Its key is in the address, so the image can be kept by browsers for good.</summary>
public sealed record GetArticleCoverQuery(Guid Id, string Key) : IRequest<Result<FileContent>>;

public sealed class SaveArticleValidator : AbstractValidator<SaveArticleCommand>
{
    public SaveArticleValidator()
    {
        this.RequireText("title", x => x.TitleEn, x => x.TitleAr, TextLength.Short);
        this.RequireText("body", x => x.BodyEn, x => x.BodyAr, Article.MaxBodyLength);
        // Base64 is a third longer than the image itself.
        RuleFor(x => x.Cover).Must(c => c is null || c.Length <= Article.MaxCoverBytes * 4 / 3 + 64).WithMessage("The cover image must be at most 1 MB.");
    }
}

public sealed partial class ArticlesHandler(INabdDb db, ICurrentUser user, IFileStorage storage, TimeProvider clock) :
    IRequestHandler<ListArticlesQuery, Result<ArticleDto[]>>,
    IRequestHandler<SaveArticleCommand, Result<ArticleDto>>,
    IRequestHandler<DeleteArticleCommand, Result>,
    IRequestHandler<GetArticleCoverQuery, Result<FileContent>>
{
    public async Task<Result<ArticleDto[]>> Handle(ListArticlesQuery q, CancellationToken ct)
    {
        var list = db.Articles.AsQueryable();
        if (!string.IsNullOrWhiteSpace(q.SpecialtyKey)) list = list.Where(a => db.Specialties.Any(s => s.Id == a.SpecialtyId && s.Key == q.SpecialtyKey));
        return (await Project(list.OrderByDescending(a => a.PublishedAt)).Take(100).ToArrayAsync(ct)).Select(a => a.ToDto()).ToArray();
    }

    public async Task<Result<ArticleDto>> Handle(SaveArticleCommand c, CancellationToken ct)
    {
        var doctor = await db.Doctors.Include(d => d.Specialties).SingleOrDefaultAsync(d => d.UserId == user.UserId && d.IsActive, ct);
        if (doctor is null) return DoctorErrors.Inactive;

        Guid? specialtyId = null;
        if (!string.IsNullOrWhiteSpace(c.SpecialtyKey))
        {
            var ids = doctor.Specialties.Select(s => s.SpecialtyId).ToList();
            specialtyId = await db.Specialties.Where(s => s.Key == c.SpecialtyKey && ids.Contains(s.Id)).Select(s => (Guid?)s.Id).FirstOrDefaultAsync(ct);
            if (specialtyId is null) return Error.Validation("article.specialty", "Choose one of your specialties, or preventive care.");
        }

        byte[]? cover = null;
        string? coverType = null;
        if (c.Cover?.StartsWith("data:", StringComparison.Ordinal) == true)
        {
            var image = ReadCover(c.Cover);
            if (image.IsFailure) return image.Error;
            (coverType, cover) = image.Value;
        }

        var (title, body) = (ValidationRules.Text(c.TitleEn, c.TitleAr), ValidationRules.Text(c.BodyEn, c.BodyAr));
        Article article;
        if (c.Id is { } id)
        {
            var found = await db.Articles.FirstOrDefaultAsync(a => a.Id == id && a.AuthorDoctorId == doctor.Id, ct);
            if (found is null) return ArticleRules.NotFound;
            var edited = found.Edit(specialtyId, title, body);
            if (edited.IsFailure) return edited.Error;
            article = found;
        }
        else
        {
            var published = Article.Publish(doctor.Id, specialtyId, title, body, clock.GetUtcNow().UtcDateTime);
            if (published.IsFailure) return published.Error;
            article = published.Value;
            db.Articles.Add(article);
        }

        string? replaced = null;
        if (cover is not null)
        {
            replaced = article.SetCover(coverType!);
            await storage.SaveAsync(article.CoverKey!, new MemoryStream(cover), ct);
        }
        try
        {
            await db.SaveChangesAsync(ct);
        }
        catch
        {
            if (cover is not null) await storage.DeleteAsync(article.CoverKey!);
            throw;
        }
        if (replaced is not null) await storage.DeleteAsync(replaced);
        return (await Project(db.Articles.Where(a => a.Id == article.Id)).SingleAsync(ct)).ToDto();
    }

    public async Task<Result> Handle(DeleteArticleCommand c, CancellationToken ct)
    {
        var article = await db.Articles.FirstOrDefaultAsync(a => a.Id == c.Id && db.Doctors.Any(d => d.Id == a.AuthorDoctorId && d.UserId == user.UserId), ct);
        if (article is null) return ArticleRules.NotFound;
        db.Articles.Remove(article);
        await db.SaveChangesAsync(ct);
        if (article.CoverKey is { } key) await storage.DeleteAsync(key);
        return Result.Success();
    }

    public async Task<Result<FileContent>> Handle(GetArticleCoverQuery q, CancellationToken ct)
    {
        // Browsers load covers without the clinic header. The id and the random key together find the one image, in any clinic.
        var type = await db.Articles.IgnoreQueryFilters().Where(a => a.Id == q.Id && a.CoverKey == q.Key).Select(a => a.CoverContentType).FirstOrDefaultAsync(ct);
        if (type is null || await storage.OpenAsync(q.Key, ct) is not { } content) return ArticleRules.NotFound;
        return new FileContent(content, type, "cover");
    }

    private static Result<(string Type, byte[] Bytes)> ReadCover(string dataUrl)
    {
        var match = DataUrl().Match(dataUrl);
        if (!match.Success || !Article.CoverTypes.Contains(match.Groups[1].Value)) return Error.Validation("article.cover", "Use a JPG, PNG or WebP image.");
        var bytes = new byte[match.Groups[2].Length * 3 / 4];
        if (!Convert.TryFromBase64String(match.Groups[2].Value, bytes, out var written)) return Error.Validation("article.cover", "This image could not be read.");
        if (written > Article.MaxCoverBytes) return Error.Validation("article.cover", "The cover image must be at most 1 MB.");
        bytes = bytes[..written];
        if (!FileSignature.Matches(match.Groups[1].Value, bytes.AsSpan(0, Math.Min(bytes.Length, FileSignature.Length))))
            return Error.Validation("article.cover", "This file is not what its type says.");
        return (match.Groups[1].Value, bytes);
    }

    [GeneratedRegex(@"^data:(image/[a-z]+);base64,([A-Za-z0-9+/]+={0,2})$")]
    private static partial Regex DataUrl();

    private sealed record Row(
        Guid Id, string? SpecialtyKey, Guid AuthorDoctorId, string AuthorNameEn, string AuthorNameAr,
        string TitleEn, string TitleAr, string BodyEn, string BodyAr, DateTime PublishedAt, string? CoverKey)
    {
        public ArticleDto ToDto() => new(Id, SpecialtyKey, AuthorDoctorId, AuthorNameEn, AuthorNameAr, TitleEn, TitleAr, BodyEn, BodyAr, PublishedAt,
            CoverKey is null ? null : $"/articles/{Id}/cover/{CoverKey}");
    }

    private IQueryable<Row> Project(IQueryable<Article> list) =>
        from a in list
        join d in db.Doctors on a.AuthorDoctorId equals d.Id
        from s in db.Specialties.Where(s => s.Id == a.SpecialtyId).DefaultIfEmpty()
        select new Row(a.Id, s == null ? null : s.Key, a.AuthorDoctorId, d.Name.En, d.Name.Ar, a.Title.En, a.Title.Ar, a.Body.En, a.Body.Ar,
            a.PublishedAt, a.CoverKey);
}
