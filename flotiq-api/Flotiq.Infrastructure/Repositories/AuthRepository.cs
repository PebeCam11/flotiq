using System.Data;
using System.Security.Cryptography;
using System.Text;
using Flotiq.Application.DTOs.Auth;
using Flotiq.Application.Interfaces;
using Flotiq.Domain.Entities;
using Flotiq.Infrastructure.Auth;
using Flotiq.Infrastructure.Data;
using Dapper;

namespace Flotiq.Infrastructure.Repositories;

public class AuthRepository : IAuthRepository
{
    private readonly DbConnectionFactory _db;

    public AuthRepository(DbConnectionFactory db)
    {
        _db = db;
    }
    
    public async Task<(Usuario? Usuario, string Mensaje)> LoginAsync(string identificador, string contrasena, CancellationToken ct = default)
    {
        var hashContrasena = PasswordHasher.Hash(contrasena);

        using var conn = _db.CreateConnection();
        var result = await conn.QueryFirstOrDefaultAsync<SpLoginResult>(new CommandDefinition(
            "SELECT * FROM fn_LoginUsuario(@Identificador, @Contrasena)",
            new { Identificador = identificador, Contrasena = hashContrasena },
            cancellationToken: ct
        ));

        if (result is null || result.Exitoso == 0)
            return (null, result?.Mensaje ?? "Credenciales incorrectas o usuario inactivo.");

        return (new Usuario
        {
            Id         = result.Id,
            Alias      = result.Alias,
            Nombres    = result.Nombres,
            Apellidos  = result.Apellidos,
            Correo     = result.Correo,
            Telefono   = result.Telefono,
            Rol        = result.Rol,
            IdCliente  = result.IdCliente,
            TarifaKm   = result.TarifaKmCliente,
            TarifaBase = result.TarifaBaseCliente,
            Empresa    = result.EmpresaCliente,
            IdOperador = result.IdOperador,
            NroLicencia          = result.NroLicencia,
            FecVenLic            = result.FecVenLic.HasValue ? DateOnly.FromDateTime(result.FecVenLic.Value) : null,
            ServiciosCompletados = result.ServiciosCompletados,
        }, string.Empty);
    }

    public async Task<CambiarContrasenaResultDto> CambiarContrasenaAsync(int idUsuario, string contrasenaActual, string contrasenaNueva, CancellationToken ct = default)
    {
        try
        {
            using var conn = _db.CreateConnection();
            var p = new DynamicParameters();
            p.Add("_IdUsuario",        idUsuario);
            p.Add("_ContrasenaActual", PasswordHasher.Hash(contrasenaActual));
            p.Add("_ContrasenaNueva",  PasswordHasher.Hash(contrasenaNueva));
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_CambiarContrasena(@_IdUsuario, @_ContrasenaActual, @_ContrasenaNueva, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new CambiarContrasenaResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
            };
        }
        catch (Exception ex)
        {
            return new CambiarContrasenaResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }


    private class SpLoginResult
    {
        public int    Exitoso   { get; set; }
        public string Mensaje   { get; set; } = string.Empty;
        public int    Id        { get; set; }
        public string Alias     { get; set; } = string.Empty;
        public string Nombres   { get; set; } = string.Empty;
        public string Apellidos { get; set; } = string.Empty;
        public string Correo    { get; set; } = string.Empty;
        public string? Telefono  { get; set; }
        public string  Rol       { get; set; } = string.Empty;
        public int?    IdCliente         { get; set; }
        public decimal? TarifaKmCliente  { get; set; }
        public decimal? TarifaBaseCliente { get; set; }
        public string?  EmpresaCliente    { get; set; }
        public int?     IdOperador        { get; set; }
        public string?  NroLicencia       { get; set; }
        public DateTime? FecVenLic        { get; set; }
        public int?     ServiciosCompletados { get; set; }
    }
}
