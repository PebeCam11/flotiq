using System.Data;
using Flotiq.Application.DTOs.Usuario;
using Flotiq.Application.Interfaces;
using Flotiq.Infrastructure.Auth;
using Flotiq.Infrastructure.Data;
using Dapper;

namespace Flotiq.Infrastructure.Repositories;

public class UsuarioRepository : IUsuarioRepository
{
    private readonly DbConnectionFactory _db;

    public UsuarioRepository(DbConnectionFactory db)
    {
        _db = db;
    }

    public async Task<UsuarioPagedDto> ListarUsuariosAsync(string? estado, int? id, string? nombre, string? correo, string? rol, int? pagina, int? tamano, CancellationToken ct = default)
    {
        using var conn  = _db.CreateConnection();
        var       param = new { Estado = estado, Id = id, Nombre = nombre, Correo = correo, Rol = rol, Pagina = pagina, Tamano = tamano };

        using var multi = await conn.QueryMultipleAsync(new CommandDefinition(
            """
            SELECT * FROM fn_ListUsuarios(@Estado, @Id, @Nombre, @Correo, @Rol, @Pagina, @Tamano);
            SELECT
              COUNT(*)                                            AS Total,
              COUNT(*) FILTER (WHERE "Rol" = 'ADMINISTRADOR')  AS TotalAdministradores,
              COUNT(*) FILTER (WHERE "Rol" = 'STAFF')          AS TotalStaff
            FROM fn_ListUsuarios(@Estado, @Id, @Nombre, @Correo, @Rol, NULL, NULL);
            """,
            param,
            commandType: CommandType.Text,
            cancellationToken: ct
        ));

        var datos = (await multi.ReadAsync<UsuarioDto>()).ToList();
        var (total, admins, staff) = await multi.ReadFirstOrDefaultAsync<(long, long, long)>();

        return new UsuarioPagedDto
        {
            Total                = total,
            TotalAdministradores = admins,
            TotalStaff           = staff,
            Datos                = datos,
        };
    }

    public async Task<UsuarioResultDto> CrearUsuarioAsync(CrearUsuarioDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var alias = (dto.Rol == "ADMINISTRADOR" || dto.Rol == "STAFF")
                ? null
                : dto.Alias;

            var p = new DynamicParameters();
            p.Add("_IdUsuario",   0,              DbType.Int32);
            p.Add("_Alias",       alias,          DbType.String);
            p.Add("_Contrasena",  PasswordHasher.HashOrEmpty(dto.Contrasena), DbType.String);
            p.Add("_Nombres",     dto.Nombres,    DbType.String);
            p.Add("_Apellidos",   dto.Apellidos,  DbType.String);
            p.Add("_Telefono",    dto.Telefono,   DbType.String);
            p.Add("_Correo",      dto.Correo,     DbType.String);
            p.Add("_Rol",         dto.Rol,        DbType.String);
            p.Add("_NroLicencia", null,           DbType.String);
            p.Add("_FecVenLic",   null,           DbType.Date);
            p.Add("_CreadoPor",      dto.CreadoPor,  DbType.Int32);
            p.Add("_ActualizadoPor", null,           DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            p.Add("_IdNuevo", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_CreUpdUsuario(@_IdUsuario, @_Alias, @_Contrasena, @_Nombres, @_Apellidos, @_Telefono, @_Correo, @_Rol, @_NroLicencia, @_FecVenLic, @_CreadoPor, @_ActualizadoPor, @_Exitoso, @_Mensaje, @_IdNuevo)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new UsuarioResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
                IdNuevo = p.Get<int>("_IdNuevo"),
            };
        }
        catch (OperationCanceledException)
        {
            return new UsuarioResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el usuario fue creado." };
        }
        catch (Exception ex)
        {
            return new UsuarioResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<UsuarioResultDto> EditarUsuarioAsync(EditarUsuarioDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdUsuario",   dto.IdUsuario,      DbType.Int32);
            p.Add("_Alias",       "",                 DbType.String);   // ignorado en actualización
            p.Add("_Contrasena",  PasswordHasher.HashOrEmpty(dto.Contrasena),     DbType.String);
            p.Add("_Nombres",     dto.Nombres,        DbType.String);
            p.Add("_Apellidos",   dto.Apellidos,      DbType.String);
            p.Add("_Telefono",    dto.Telefono,       DbType.String);
            p.Add("_Correo",      dto.Correo,         DbType.String);
            p.Add("_Rol",         dto.Rol,            DbType.String);
            p.Add("_NroLicencia", null,               DbType.String);
            p.Add("_FecVenLic",   null,               DbType.Date);
            p.Add("_CreadoPor",      null,               DbType.Int32);
            p.Add("_ActualizadoPor", dto.ActualizadoPor, DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            p.Add("_IdNuevo", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_CreUpdUsuario(@_IdUsuario, @_Alias, @_Contrasena, @_Nombres, @_Apellidos, @_Telefono, @_Correo, @_Rol, @_NroLicencia, @_FecVenLic, @_CreadoPor, @_ActualizadoPor, @_Exitoso, @_Mensaje, @_IdNuevo)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new UsuarioResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
                IdNuevo = p.Get<int>("_IdNuevo"),
            };
        }
        catch (OperationCanceledException)
        {
            return new UsuarioResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el usuario fue actualizado." };
        }
        catch (Exception ex)
        {
            return new UsuarioResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<UsuarioResultDto> ActualizarEstadoUsuarioAsync(UpdEstadoUsuarioDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdUsuario",      dto.IdUsuario,      DbType.Int32);
            p.Add("_NuevoEstado",    dto.NuevoEstado,    DbType.String);
            p.Add("_ActualizadoPor", dto.ActualizadoPor, DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_UpdEstadoUsuario(@_IdUsuario, @_NuevoEstado, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new UsuarioResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
            };
        }
        catch (Exception ex)
        {
            return new UsuarioResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }


}
