using System.Threading.Channels;
using MailKit.Net.Smtp;
using MailKit.Security;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using MimeKit;
using Nabd.Application;

namespace Nabd.Infrastructure.Mail;

public sealed class GmailOtpSettings
{
    public string Host { get; init; } = "smtp.gmail.com";
    public int Port { get; init; } = 587;
    public string SenderName { get; init; } = "NABD نبض";
    public string Username { get; init; } = "";
    public string AppPassword { get; init; } = "";

    public bool IsConfigured => Username.Length > 0 && AppPassword.Length > 0;
}

public interface IEmailSender
{
    Task SendAsync(EmailMessage message, CancellationToken ct);
}

public sealed class GmailSender(IOptions<GmailOtpSettings> options) : IEmailSender
{
    private const string LogoResource = "Nabd.Infrastructure.Mail.nabd-logo.png";
    private const string LogoCid = "nabd-logo";

    private static readonly byte[] LogoBytes = LoadLogo();

    private static byte[] LoadLogo()
    {
        using var stream = typeof(GmailSender).Assembly.GetManifestResourceStream(LogoResource)
            ?? throw new InvalidOperationException($"Missing embedded email logo resource: {LogoResource}");
        using var copy = new MemoryStream();
        stream.CopyTo(copy);
        return copy.ToArray();
    }

    public async Task SendAsync(EmailMessage message, CancellationToken ct)
    {
        var settings = options.Value;
        using var mail = BuildMessage(settings, message);
        using var client = new SmtpClient();
        await client.ConnectAsync(settings.Host, settings.Port, SecureSocketOptions.StartTls, ct);
        // Google shows app passwords with spaces, which are not part of the password.
        await client.AuthenticateAsync(settings.Username, settings.AppPassword.Replace(" ", ""), ct);
        await client.SendAsync(mail, ct);
        await client.DisconnectAsync(true, ct);
    }

    public static MimeMessage BuildMessage(GmailOtpSettings settings, EmailMessage message)
    {
        var mail = new MimeMessage { Subject = message.Subject };
        mail.From.Add(new MailboxAddress(settings.SenderName, settings.Username));
        mail.To.Add(MailboxAddress.Parse(message.To));

        var builder = new BodyBuilder { TextBody = message.Body };
        if (!string.IsNullOrEmpty(message.HtmlBody))
        {
            builder.HtmlBody = message.HtmlBody;
            if (message.HtmlBody.Contains($"cid:{LogoCid}", StringComparison.Ordinal))
            {
                var logo = builder.LinkedResources.Add("nabd-logo.png", LogoBytes, new ContentType("image", "png"));
                logo.ContentId = LogoCid;
                logo.ContentDisposition = new ContentDisposition(ContentDisposition.Inline);
            }
        }

        mail.Body = builder.ToMessageBody();
        return mail;
    }
}

/// <summary>Writes emails, with their codes, to the console. Used only in Development, when Gmail is not set up.</summary>
public sealed class ConsoleEmailSender(ILogger<ConsoleEmailSender> logger) : IEmailSender
{
    public Task SendAsync(EmailMessage message, CancellationToken ct)
    {
        logger.LogWarning("Gmail is not set up, so this email was not sent.\nTo: {To}\n{Subject}\n{Body}", message.To, message.Subject, message.Body);
        return Task.CompletedTask;
    }
}

/// <summary>Waiting emails are kept in memory. If the server stops, the person asks for a new code.</summary>
public sealed class EmailQueue : IEmailQueue
{
    private readonly Channel<EmailMessage> _channel = Channel.CreateBounded<EmailMessage>(new BoundedChannelOptions(1000) { FullMode = BoundedChannelFullMode.DropOldest });

    public ChannelReader<EmailMessage> Reader => _channel.Reader;
    public void Enqueue(EmailMessage message) => _channel.Writer.TryWrite(message);
}

public sealed class EmailWorker(EmailQueue queue, IEmailSender sender, ILogger<EmailWorker> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        await foreach (var message in queue.Reader.ReadAllAsync(stoppingToken))
        {
            for (var attempt = 1; attempt <= 3; attempt++)
            {
                try
                {
                    await sender.SendAsync(message, stoppingToken);
                    break;
                }
                catch (Exception e) when (e is not OperationCanceledException || !stoppingToken.IsCancellationRequested)
                {
                    // The address and the code stay out of the log.
                    logger.LogError(e, "Sending an email failed (attempt {Attempt} of 3).", attempt);
                    if (attempt < 3) await Task.Delay(TimeSpan.FromSeconds(2 * attempt), stoppingToken);
                }
            }
        }
    }
}
