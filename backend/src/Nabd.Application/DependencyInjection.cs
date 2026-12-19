using FluentValidation;
using Microsoft.Extensions.DependencyInjection;
using Nabd.Application.Access;
using Nabd.Application.Auth;
using Nabd.Application.Clinics;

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
        services.AddSingleton<TenantRunner>();
        services.AddSingleton(TimeProvider.System);
        return services;
    }
}
