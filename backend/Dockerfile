# Stage 1: Build & Publish (.NET 10)
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# Copy csproj files first for Docker layer caching
COPY src/Magique.Domain/Magique.Domain.csproj src/Magique.Domain/
COPY src/Magique.Application/Magique.Application.csproj src/Magique.Application/
COPY src/Magique.Infrastructure/Magique.Infrastructure.csproj src/Magique.Infrastructure/
COPY src/Magique.Api/Magique.Api.csproj src/Magique.Api/

RUN dotnet restore src/Magique.Api/Magique.Api.csproj

# Copy full backend source and publish
COPY src/ src/
RUN dotnet publish src/Magique.Api/Magique.Api.csproj \
    -c Release \
    -o /app/publish \
    --no-restore

# Stage 2: Runtime
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app

ENV ASPNETCORE_URLS=http://+:8080
ENV ASPNETCORE_ENVIRONMENT=Production
EXPOSE 8080

COPY --from=build /app/publish .

# Ensure local fallback uploads directory exists and is writable
RUN mkdir -p /app/wwwroot/uploads /app/private-files && chown -R app:app /app
USER app

ENTRYPOINT ["dotnet", "Magique.Api.dll"]
