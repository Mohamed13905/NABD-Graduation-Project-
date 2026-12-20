using FluentValidation;
using Microsoft.Extensions.DependencyInjection;
using Nabd.Application.Access;
using Nabd.Application.Appointments;
using Nabd.Application.Auth;
using Nabd.Application.Clinics;
using Nabd.Application.Conversations;
using Nabd.Application.Payments;

namespace Nabd.Application;

public static class DependencyInjection
{
    public static IServiceCollection AddApplication(this IServiceCollection services)
    {
        var assembly = typeof(DependencyInjection).Assembly;
        services.AddMediatR(c => c
            .RegisterServicesFromAssembly(assembly)
            .AddOpenBehavior(typeof(ValidationBehavior<,>))
            .AddOpenBehavior(typeof(RetryBehavior<,>)));
        services.AddValidatorsFromAssembly(assembly);
        services.AddScoped<TenantContext>();
        services.AddScoped<ITenantContext>(s => s.GetRequiredService<TenantContext>());
        services.AddScoped<IDomainEventDispatcher, DomainEventDispatcher>();
        services.AddScoped<OtpService>();
        services.AddScoped<SessionService>();
        services.AddScoped<StaffInvitations>();
        services.AddScoped<AccessRules>();
        services.AddScoped<Availability>();
        services.AddScoped<BookingChanges>();
        services.AddScoped<PaymentCallbacks>();
        services.AddScoped<EmergencyAlerts>();
        services.AddSingleton<TenantRunner>();
        services.AddSingleton(TimeProvider.System);
        return services;
    }
}
