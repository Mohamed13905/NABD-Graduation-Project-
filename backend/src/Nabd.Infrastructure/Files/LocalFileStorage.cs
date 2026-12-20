using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;
using Nabd.Application.Conversations;

namespace Nabd.Infrastructure.Files;

public sealed class StorageSettings
{
    /// <summary>A full path, or a folder inside the API's own. Never a folder that is served to browsers.</summary>
    public string RootPath { get; init; } = "uploads";
}

/// <summary>Files on this server's disk. Several servers need shared storage behind the same interface.</summary>
public sealed class LocalFileStorage(IOptions<StorageSettings> options, IHostEnvironment host) : IFileStorage
{
    private readonly string _root = Path.GetFullPath(options.Value.RootPath, host.ContentRootPath);

    public async Task SaveAsync(string key, Stream content, CancellationToken ct)
    {
        Directory.CreateDirectory(_root);
        try
        {
            await using var file = new FileStream(PathOf(key), FileMode.CreateNew, FileAccess.Write, FileShare.None, 81920, useAsync: true);
            await content.CopyToAsync(file, ct);
        }
        catch
        {
            await DeleteAsync(key);
            throw;
        }
    }

    public Task<Stream?> OpenAsync(string key, CancellationToken ct) => Task.FromResult<Stream?>(
        File.Exists(PathOf(key)) ? new FileStream(PathOf(key), FileMode.Open, FileAccess.Read, FileShare.Read, 81920, useAsync: true) : null);

    public Task DeleteAsync(string key)
    {
        File.Delete(PathOf(key));
        return Task.CompletedTask;
    }

    private string PathOf(string key) => Guid.TryParseExact(key, "N", out var id) ? Path.Combine(_root, id.ToString("N")) : throw new ArgumentException("Not a storage key.", nameof(key));
}
