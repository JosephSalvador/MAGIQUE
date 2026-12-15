using FluentValidation;
using MediatR;
using Microsoft.Extensions.DependencyInjection;
using Magique.Application.Common.Behaviors;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Finance.Services;

namespace Magique.Application;

public static class DependencyInjection
{
    public static IServiceCollection AddApplication(this IServiceCollection services)
    {
        var assembly = typeof(DependencyInjection).Assembly;

        services.AddMediatR(cfg =>
        {
            cfg.RegisterServicesFromAssembly(assembly);
            cfg.AddBehavior(typeof(IPipelineBehavior<,>), typeof(ValidationBehavior<,>));
        });

        // Register all FluentValidation IValidator<T> implementations in the Application assembly
        var validatorInterfaceType = typeof(IValidator<>);
        foreach (var type in assembly.GetTypes().Where(t => !t.IsAbstract && !t.IsInterface))
        {
            var interfaces = type.GetInterfaces()
                .Where(i => i.IsGenericType && i.GetGenericTypeDefinition() == validatorInterfaceType);
            foreach (var iface in interfaces)
            {
                services.AddTransient(iface, type);
            }
        }

        services.AddScoped<IGeneralLedgerService, GeneralLedgerService>();

        return services;
    }
}
