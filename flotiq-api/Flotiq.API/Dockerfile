# Etapa de compilación
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# Copiar archivos de proyecto
COPY ["Flotiq.API/Flotiq.API.csproj", "Flotiq.API/"]
COPY ["Flotiq.Application/Flotiq.Application.csproj", "Flotiq.Application/"]
COPY ["Flotiq.Domain/Flotiq.Domain.csproj", "Flotiq.Domain/"]
COPY ["Flotiq.Infrastructure/Flotiq.Infrastructure.csproj", "Flotiq.Infrastructure/"]

# Restaurar dependencias
RUN dotnet restore "Flotiq.API/Flotiq.API.csproj"

# Copiar todo el código
COPY . .

# Publicar
WORKDIR "/src/Flotiq.API"
RUN dotnet publish "Flotiq.API.csproj" -c Release -o /app/publish /p:UseAppHost=false

# Etapa de ejecución
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app

COPY --from=build /app/publish .

EXPOSE 8080
ENV ASPNETCORE_HTTP_PORTS=8080

ENTRYPOINT ["dotnet", "Flotiq.API.dll"]