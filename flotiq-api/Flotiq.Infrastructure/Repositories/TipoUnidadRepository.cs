using System.Data;
using System.Text.Json;
using Flotiq.Application.DTOs.TipoUnidad;
using Flotiq.Application.Interfaces;
using Flotiq.Infrastructure.Data;
using Dapper;

namespace Flotiq.Infrastructure.Repositories;

public class TipoUnidadRepository : ITipoUnidadRepository
{
    private static readonly JsonSerializerOptions _camelCase = new(JsonSerializerDefaults.Web);

    private readonly DbConnectionFactory _db;

    public TipoUnidadRepository(DbConnectionFactory db)
    {
        _db = db;
    }

    public async Task<IEnumerable<TipoUnidadDto>> ListarAsync(string? estado, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        return await conn.QueryAsync<TipoUnidadDto>(new CommandDefinition(
            "SELECT * FROM fn_ListTiposUnidad(@Estado)",
            new { Estado = estado },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));
    }

    public async Task<TipoUnidadResultDto> GuardarAsync(GuardarTipoUnidadDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_Id",               dto.Id,                                                   DbType.Int32);
            p.Add("_Nombre",           dto.Nombre,                                               DbType.String);
            p.Add("_Descripcion",      dto.Descripcion,                                          DbType.String);
            p.Add("_Icono",            dto.Icono,                                                DbType.String);
            p.Add("_UnidadCapacidad",  dto.UnidadCapacidad,                                      DbType.String);
            p.Add("_CapacidadMaxima",  dto.CapacidadMaxima,                                      DbType.Int16);
            p.Add("_EsquemaAtributos", JsonSerializer.Serialize(dto.EsquemaAtributos, _camelCase), DbType.String);
            p.Add("_UsuarioId",        dto.UsuarioId,                                            DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            p.Add("_IdNuevo", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_CreUpdTipoUnidad(@_Id, @_Nombre, @_Descripcion, @_Icono, @_UnidadCapacidad, @_CapacidadMaxima, @_EsquemaAtributos::jsonb, @_UsuarioId, @_Exitoso, @_Mensaje, @_IdNuevo)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new TipoUnidadResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
                IdNuevo = p.Get<int>("_IdNuevo"),
            };
        }
        catch (OperationCanceledException)
        {
            return new TipoUnidadResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new TipoUnidadResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<TipoUnidadResultDto> ActualizarEstadoAsync(int id, string nuevoEstado, int actualizadoPor, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_Id",             id,             DbType.Int32);
            p.Add("_NuevoEstado",    nuevoEstado,    DbType.String);
            p.Add("_ActualizadoPor", actualizadoPor, DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_UpdEstadoTipoUnidad(@_Id, @_NuevoEstado, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new TipoUnidadResultDto { Exitoso = p.Get<int>("_Exitoso"), Mensaje = p.Get<string>("_Mensaje"), IdNuevo = id };
        }
        catch (OperationCanceledException)
        {
            return new TipoUnidadResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new TipoUnidadResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }
}
