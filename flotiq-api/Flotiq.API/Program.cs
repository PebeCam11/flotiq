using System.Security.Claims;
using System.Text;
using System.Threading.RateLimiting;
using Flotiq.API.Middlewares;
using Flotiq.Application.Interfaces;
using Flotiq.Application.Services;
using Flotiq.Infrastructure.Auth;
using Flotiq.Infrastructure.Data;
using Flotiq.Infrastructure.Repositories;
using Flotiq.Infrastructure.Services;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.IdentityModel.Tokens;
using Serilog;

using System.Text.Json;
using Flotiq.Application.DTOs.Reserva;
using Flotiq.Application.DTOs.TipoUnidad;
using Dapper;

// Columnas jsonb / json → objetos .NET
SqlMapper.AddTypeHandler(new JsonTypeHandler<List<ItemServicioDto>>());
SqlMapper.AddTypeHandler(new JsonTypeHandler<List<AtributoEsquemaDto>>());
SqlMapper.AddTypeHandler(new JsonTypeHandler<Dictionary<string, JsonElement>>());
SqlMapper.AddTypeHandler(new JsonTypeHandler<Dictionary<string, string>>());
SqlMapper.AddTypeHandler(new JsonTypeHandler<Dictionary<string, bool>>());
SqlMapper.AddTypeHandler(new JsonTypeHandler<List<string>>());
SqlMapper.AddTypeHandler(new DateOnlyTypeHandler());
SqlMapper.AddTypeHandler(new NullableDateOnlyTypeHandler());
SqlMapper.AddTypeHandler(new TimeOnlyTypeHandler());
SqlMapper.AddTypeHandler(new NullableTimeOnlyTypeHandler());

var builder = WebApplication.CreateBuilder(args);

builder.Host.UseSerilog((ctx, config) =>
    config.ReadFrom.Configuration(ctx.Configuration));

// Conexión a base de datos (PostgreSQL)
var connectionString = builder.Configuration.GetConnectionString("PostgreSQL")
    ?? throw new InvalidOperationException("Falta ConnectionStrings:PostgreSQL en la configuración.");
builder.Services.AddSingleton(new DbConnectionFactory(connectionString));

// Empresa (marca, terminología y módulos de la instancia)
builder.Services.AddScoped<IEmpresaRepository, EmpresaRepository>();
builder.Services.AddScoped<EmpresaService>();

// Tipos de unidad
builder.Services.AddScoped<ITipoUnidadRepository, TipoUnidadRepository>();
builder.Services.AddScoped<TipoUnidadService>();

// Auth
builder.Services.AddScoped<IAuthRepository, AuthRepository>();
builder.Services.AddScoped<AuthService>();
builder.Services.AddSingleton<IJwtService, JwtService>();

// Clientes
builder.Services.AddScoped<IClienteRepository, ClienteRepository>();
builder.Services.AddScoped<ClienteService>();

// Configuracion
builder.Services.AddScoped<IConfiguracionRepository, ConfiguracionRepository>();
builder.Services.AddScoped<ConfiguracionService>();

// Agenda
builder.Services.AddScoped<IAgendaRepository, AgendaRepository>();
builder.Services.AddScoped<AgendaService>();

// Fecha local (zona horaria centralizada)
builder.Services.AddScoped<IFechaService, FechaService>();

// Reservas
builder.Services.AddScoped<IReservaRepository, ReservaRepository>();
builder.Services.AddScoped<ReservaService>();

// Operadores
builder.Services.AddScoped<IOperadorRepository, OperadorRepository>();
builder.Services.AddScoped<OperadorService>();

// Operaciones
builder.Services.AddScoped<IOperacionRepository, OperacionRepository>();
builder.Services.AddScoped<OperacionService>();

// Flota
builder.Services.AddScoped<IFlotaRepository, FlotaRepository>();
builder.Services.AddScoped<FlotaService>();

// Usuarios
builder.Services.AddScoped<IUsuarioRepository, UsuarioRepository>();
builder.Services.AddScoped<UsuarioService>();

// Reportes
builder.Services.AddScoped<IReporteRepository, ReporteRepository>();
builder.Services.AddScoped<ReporteService>();

// Google Maps
builder.Services.AddHttpClient<IGoogleMapsService, GoogleMapsService>();

// Controllers
builder.Services.AddControllers()
    .AddMvcOptions(options =>
    {
        options.ModelBindingMessageProvider.SetAttemptedValueIsInvalidAccessor((value, name) =>
            $"El valor '{value}' no es válido para el campo '{name}'.");
        options.ModelBindingMessageProvider.SetValueMustNotBeNullAccessor(name =>
            $"El campo '{name}' es requerido.");
        options.ModelBindingMessageProvider.SetNonPropertyAttemptedValueIsInvalidAccessor(value =>
            $"El valor '{value}' no es válido.");
    });
builder.Services.Configure<Microsoft.AspNetCore.Mvc.ApiBehaviorOptions>(options =>
{
    options.InvalidModelStateResponseFactory = ctx =>
    {
        var errores = ctx.ModelState
            .Where(e => e.Value?.Errors.Count > 0)
            .SelectMany(e => e.Value!.Errors.Select(x => x.ErrorMessage))
            .ToList();

        return new Microsoft.AspNetCore.Mvc.BadRequestObjectResult(new
        {
            exitoso = 0,
            mensaje = string.Join("\n", errores.Select(e => $"• {e}")),
        });
    };
});

// Swagger
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

// JWT
var jwtConfig = builder.Configuration.GetSection("Jwt");
var key = Encoding.UTF8.GetBytes(jwtConfig["Key"]!);

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = jwtConfig["Issuer"],
            ValidAudience = jwtConfig["Audience"],
            IssuerSigningKey = new SymmetricSecurityKey(key),
            ClockSkew = TimeSpan.Zero
        };
    });

// builder.Services.AddAuthorizationBuilder()
//     .SetFallbackPolicy(new Microsoft.AspNetCore.Authorization.AuthorizationPolicyBuilder()
//         .RequireAuthenticatedUser()
//         .Build());

builder.Services.AddAuthorization();

// CORS: "Cors:AllowedOrigins" separado por comas; vacío o "*" permite cualquier origen
var allowedOrigins = (builder.Configuration["Cors:AllowedOrigins"] ?? "")
    .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
    {
        if (allowedOrigins.Length == 0 || allowedOrigins.Contains("*"))
            policy.AllowAnyOrigin();
        else
            policy.WithOrigins(allowedOrigins);

        policy.AllowAnyHeader().AllowAnyMethod();
    });
});

// Request Timeouts
builder.Services.AddRequestTimeouts(options =>
{
    options.AddPolicy("corto", TimeSpan.FromSeconds(10));
    options.AddPolicy("largo",  TimeSpan.FromSeconds(30));
});

// Rate Limiting
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;

    // Los límites se cuentan por usuario autenticado (o por IP si no hay sesión),
    // no de forma global: así un usuario no agota el cupo de todos los demás.
    static string Clave(HttpContext ctx, bool soloIp) =>
        (!soloIp ? ctx.User.FindFirstValue(ClaimTypes.NameIdentifier) : null) is { } id
            ? "u:" + id
            : "ip:" + (ctx.Connection.RemoteIpAddress?.ToString() ?? "desconocida");

    static FixedWindowRateLimiterOptions Ventana(int permisos) => new()
    {
        PermitLimit          = permisos,
        Window               = TimeSpan.FromMinutes(1),
        QueueProcessingOrder = QueueProcessingOrder.OldestFirst,
        QueueLimit           = 0,
    };

    // login y cambio de contraseña: por IP (frena la fuerza bruta)
    options.AddPolicy("login",     ctx => RateLimitPartition.GetFixedWindowLimiter(Clave(ctx, soloIp: true),  _ => Ventana(10)));
    options.AddPolicy("lectura",   ctx => RateLimitPartition.GetFixedWindowLimiter(Clave(ctx, soloIp: false), _ => Ventana(120)));
    options.AddPolicy("escritura", ctx => RateLimitPartition.GetFixedWindowLimiter(Clave(ctx, soloIp: false), _ => Ventana(30)));
});

//Configuración zona horaria Npgsql
AppContext.SetSwitch("Npgsql.EnableLegacyTimestampBehavior", true);

var app = builder.Build();

app.UseSerilogRequestLogging();

app.UseCors();

app.UseMiddleware<ErrorHandlingMiddleware>();

// if (app.Environment.IsDevelopment())
// {
//     app.UseSwagger();
//     app.UseSwaggerUI();
// }

app.UseSwagger();
app.UseSwaggerUI();

app.UseRequestTimeouts();
app.UseAuthentication();
app.UseRateLimiter();   // después de la autenticación: los límites se cuentan por usuario
app.UseAuthorization();

app.MapControllers();

app.Run();
