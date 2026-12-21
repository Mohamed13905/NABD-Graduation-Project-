using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Nabd.Application;
using Nabd.Application.Conversations;
using Nabd.Application.Payments;
using Nabd.Domain.Common;
using Nabd.Infrastructure.Ai;
using Nabd.Infrastructure.Files;
using Nabd.Infrastructure.Mail;
using Nabd.Infrastructure.Payments;
using Nabd.Infrastructure.Persistence;
using Nabd.Infrastructure.Security;

namespace Nabd.Infrastructure;

public static class DependencyInjection
{
    public const string ConnectionName = "Nabd";

    public static IServiceCollection AddInfrastructure(this IServiceCollection services, IConfiguration configuration, bool isDevelopment)
    {
        var connection = configuration.GetConnectionString(ConnectionName);
        if (string.IsNullOrWhiteSpace(connection))
            throw new InvalidOperationException($"Set ConnectionStrings:{ConnectionName} in user-secrets or the environment. See backend/README.md.");
        // Automatic retries are off, because they do not work with the explicit transactions that booking needs.
        services.AddDbContext<NabdDbContext>(o => o.UseSqlServer(connection));
        services.AddScoped<INabdDb>(s => s.GetRequiredService<NabdDbContext>());

        services.AddOptions<JwtSettings>().Bind(configuration.GetSection("Jwt")).ValidateDataAnnotations().ValidateOnStart();
        services.AddSingleton<ITokenService, TokenService>();
        services.AddSingleton<IPasswordService, PasswordService>();
        services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer();
        services.AddSingleton<IConfigureOptions<JwtBearerOptions>, ConfigureJwtBearer>();

        var gmail = configuration.GetSection("GmailOtp");
        services.Configure<GmailOtpSettings>(gmail);
        if ((gmail.Get<GmailOtpSettings>() ?? new()).IsConfigured) services.AddSingleton<IEmailSender, GmailSender>();
        else if (isDevelopment) services.AddSingleton<IEmailSender, ConsoleEmailSender>();
        else throw new InvalidOperationException("Set GmailOtp:Username and GmailOtp:AppPassword. Without them nobody can confirm an email address.");
        services.AddSingleton<EmailQueue>();
        services.AddSingleton<IEmailQueue>(s => s.GetRequiredService<EmailQueue>());
        services.AddHostedService<EmailWorker>();
        services.AddHostedService<ExpiredSignInCleanup>();

        services.AddOptions<PaymobSettings>().Bind(configuration.GetSection("Paymob"))
            .Validate(p => p.IsValid, "Paymob is only partly set up. Set every Paymob key listed in backend/README.md, or none of them.").ValidateOnStart();
        services.AddHttpClient<IPaymentGateway, PaymobGateway>((s, http) =>
        {
            http.BaseAddress = new Uri(s.GetRequiredService<IOptions<PaymobSettings>>().Value.BaseUrl);
            http.Timeout = TimeSpan.FromSeconds(20);
        });
        services.AddSingleton<PaymobCallbackReader>();
        services.AddSingleton<HoldExpiry>();
        services.AddHostedService(s => s.GetRequiredService<HoldExpiry>());

        services.AddOptions<N8nSettings>().Bind(configuration.GetSection("N8n"))
            .Validate(n => n.IsValid, "n8n is only partly set up. Set N8n:BaseUrl (https) and N8n:WebhookSecret, or neither.").ValidateOnStart();
        services.AddHttpClient<IAiAssistant, N8nAssistant>((s, http) =>
            {
                var settings = s.GetRequiredService<IOptions<N8nSettings>>().Value;
                if (settings.IsConfigured) http.BaseAddress = new Uri(settings.BaseUrl);
                http.Timeout = TimeSpan.FromSeconds(settings.TimeoutSeconds);
                http.MaxResponseContentBufferSize = 1024 * 1024;
            })
            // A redirect would send the secret and the patient's message to another address.
            .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler { AllowAutoRedirect = false });
        services.AddSingleton<AiSummaries>();
        services.AddHostedService(s => s.GetRequiredService<AiSummaries>());
        services.AddScoped<ConversationClinics>();
        services.AddOptions<EmergencySettings>().Bind(configuration.GetSection("Emergency")).ValidateDataAnnotations().ValidateOnStart();
        services.AddSingleton<EmergencyEscalation>();
        services.AddHostedService(s => s.GetRequiredService<EmergencyEscalation>());
        services.Configure<StorageSettings>(configuration.GetSection("Storage"));
        services.AddSingleton<IFileStorage, LocalFileStorage>();
        return services;
    }
}

/// <summary>Lets "dotnet ef" run without starting the API. Creating a migration needs no database.</summary>
internal sealed class DesignTimeFactory : IDesignTimeDbContextFactory<NabdDbContext>
{
    public NabdDbContext CreateDbContext(string[] args)
    {
        var connection = Environment.GetEnvironmentVariable($"ConnectionStrings__{DependencyInjection.ConnectionName}");
        var options = new DbContextOptionsBuilder<NabdDbContext>().UseSqlServer(connection).Options;
        return new NabdDbContext(options, new TenantContext(), TimeProvider.System, new NoEvents());
    }

    private sealed class NoEvents : IDomainEventDispatcher
    {
        public Task DispatchAsync(IReadOnlyCollection<IDomainEvent> events, CancellationToken ct) => Task.CompletedTask;
    }
}
