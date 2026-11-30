using System.Data;
using System.Text.Json;
using Flotiq.Application.DTOs.Flota;
using Flotiq.Application.Interfaces;
using Flotiq.Infrastructure.Data;
using Dapper;

namespace Flotiq.Infrastructure.Repositories;

public class FlotaRepository : IFlotaRepository
{
    private readonly DbConnectionFactory _db;

    public FlotaRepository(DbConnectionFactory db)
    {
        _db = db;
    }

    public async Task<UnidadPagedDto> ListarUnidadesAsync(string? estado, string? estadoOperacion, int? id, string? codigo, string? marca, string? modelo, int? pagina, int? tamano, int? idTipoUnidad = null, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        var param = new { Estado = estado, EstadoOperacion = estadoOperacion, Id = id, Codigo = codigo, Marca = marca, Modelo = modelo, Pagina = pagina, Tamano = tamano, IdTipoUnidad = idTipoUnidad };

        using var multi = await conn.QueryMultipleAsync(new CommandDefinition(
            """
            SELECT * FROM fn_ListUnidades(@Estado, @EstadoOperacion, @Id, @Codigo, @Marca, @Modelo, @Pagina, @Tamano, @IdTipoUnidad);
            SELECT
                COUNT(*)                                                                              AS Total,
                COUNT(*) FILTER (WHERE "EstadoOperacion" = 'OPERATIVA')                              AS Operativas,
                COUNT(*) FILTER (WHERE "EstadoOperacion" = 'ENTALLER')                               AS EnTaller,
                COUNT(*) FILTER (WHERE "FecVenDocumentoRaw" <= CURRENT_DATE + INTERVAL '30 days')          AS SegurosCriticos
            FROM fn_ListUnidades(@Estado, @EstadoOperacion, @Id, @Codigo, @Marca, @Modelo, NULL, NULL, @IdTipoUnidad);
            """,
            param,
            commandType: CommandType.Text,
            cancellationToken: ct
        ));

        var datos = (await multi.ReadAsync<UnidadDto>()).ToList();
        var (total, operativas, enTaller, segurosCriticos) = await multi.ReadFirstOrDefaultAsync<(long, long, long, long)>();

        return new UnidadPagedDto
        {
            Total           = total,
            Operativas      = operativas,
            EnTaller        = enTaller,
            SegurosCriticos = segurosCriticos,
            Datos           = datos,
        };
    }

    public async Task<IEnumerable<BitaMantDto>> ListarBitaMantAsync(int idUnidad, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        return await conn.QueryAsync<BitaMantDto>(new CommandDefinition(
            "SELECT * FROM fn_ListBitaMant(@IdUnidad)",
            new { IdUnidad = idUnidad },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));
    }

    public async Task<UnidadResultDto> CrearUnidadAsync(CrearUnidadDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdUnidad",         0,                                           DbType.Int32);
            p.Add("_Codigo",          dto.Codigo,                                   DbType.String);
            p.Add("_Marca",          dto.Marca,                                   DbType.String);
            p.Add("_Modelo",         dto.Modelo,                                  DbType.String);
            p.Add("_AnioFabricacion", dto.AnioFabricacion,                          DbType.Int16);
            p.Add("_Capacidad",      dto.Capacidad,                               DbType.Int16);
            p.Add("_FecVenDocumento",      dto.FecVenDocumento.ToDateTime(TimeOnly.MinValue), DbType.Date);
            p.Add("_IdTipoUnidad",   dto.IdTipoUnidad,                            DbType.Int32);
            p.Add("_Atributos",      JsonSerializer.Serialize(dto.Atributos),     DbType.String);
            p.Add("_CreadoPor",      dto.CreadoPor,                               DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            p.Add("_IdNuevo", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_CreUpdUnidad(@_IdUnidad, @_Codigo, @_Marca, @_Modelo, @_AnioFabricacion, @_Capacidad, @_FecVenDocumento, @_IdTipoUnidad, @_Atributos::jsonb, @_CreadoPor, @_Exitoso, @_Mensaje, @_IdNuevo)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new UnidadResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
                IdNuevo = p.Get<int>("_IdNuevo"),
            };
        }
        catch (OperationCanceledException)
        {
            return new UnidadResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si la unidad fue creada." };
        }
        catch (Exception ex)
        {
            return new UnidadResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<UnidadResultDto> EditarUnidadAsync(EditarUnidadDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdUnidad",         dto.IdUnidad,                                  DbType.Int32);
            p.Add("_Codigo",          dto.Codigo,                                   DbType.String);
            p.Add("_Marca",          dto.Marca,                                   DbType.String);
            p.Add("_Modelo",         dto.Modelo,                                  DbType.String);
            p.Add("_AnioFabricacion", dto.AnioFabricacion,                          DbType.Int16);
            p.Add("_Capacidad",      dto.Capacidad,                               DbType.Int16);
            p.Add("_FecVenDocumento",      dto.FecVenDocumento.ToDateTime(TimeOnly.MinValue), DbType.Date);
            p.Add("_IdTipoUnidad",   dto.IdTipoUnidad,                            DbType.Int32);
            p.Add("_Atributos",      JsonSerializer.Serialize(dto.Atributos),     DbType.String);
            p.Add("_CreadoPor",      dto.ActualizadoPor,                          DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            p.Add("_IdNuevo", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_CreUpdUnidad(@_IdUnidad, @_Codigo, @_Marca, @_Modelo, @_AnioFabricacion, @_Capacidad, @_FecVenDocumento, @_IdTipoUnidad, @_Atributos::jsonb, @_CreadoPor, @_Exitoso, @_Mensaje, @_IdNuevo)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new UnidadResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
                IdNuevo = p.Get<int>("_IdNuevo"),
            };
        }
        catch (OperationCanceledException)
        {
            return new UnidadResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si la unidad fue actualizada." };
        }
        catch (Exception ex)
        {
            return new UnidadResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<UnidadResultDto> ActualizarEstadoAsync(UpdEstadoUnidadDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdUnidad",         dto.IdUnidad,         DbType.Int32);
            p.Add("_NuevoEstado",    dto.NuevoEstado,    DbType.String);
            p.Add("_ActualizadoPor", dto.ActualizadoPor, DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_UpdEstadoUnidad(@_IdUnidad, @_NuevoEstado, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new UnidadResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
            };
        }
        catch (OperationCanceledException)
        {
            return new UnidadResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el estado de la unidad fue actualizado." };
        }
        catch (Exception ex)
        {
            return new UnidadResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<IEnumerable<ReservaALiberarDto>> ListarReservasALiberarAsync(int idUnidad, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        return await conn.QueryAsync<ReservaALiberarDto>(new CommandDefinition(
            "SELECT * FROM fn_ListReservasALiberar(@IdUnidad)",
            new { IdUnidad = idUnidad },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));
    }

    public async Task<UnidadResultDto> IngresoTallerAsync(IngresoTallerDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdUnidad",            dto.IdUnidad,            DbType.Int32);
            p.Add("_NombreResponsable", dto.NombreResponsable, DbType.String);
            p.Add("_Kilometraje",       dto.Kilometraje,       DbType.Int32);
            p.Add("_Nota",              dto.Nota,              DbType.String);
            p.Add("_ActualizadoPor",    dto.ActualizadoPor,    DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_IngresoTaller(@_IdUnidad, @_NombreResponsable, @_Kilometraje, @_Nota, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new UnidadResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
            };
        }
        catch (OperationCanceledException)
        {
            return new UnidadResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si la unidad fue enviada a taller." };
        }
        catch (Exception ex)
        {
            return new UnidadResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<UnidadResultDto> RetornoOperativaAsync(RetornoOperativaDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdUnidad",            dto.IdUnidad,            DbType.Int32);
            p.Add("_NombreResponsable", dto.NombreResponsable, DbType.String);
            p.Add("_Kilometraje",       dto.Kilometraje,       DbType.Int32);
            p.Add("_Nota",              dto.Nota,              DbType.String);
            p.Add("_ActualizadoPor",    dto.ActualizadoPor,    DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_RetornoOperativa(@_IdUnidad, @_NombreResponsable, @_Kilometraje, @_Nota, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new UnidadResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje"),
            };
        }
        catch (OperationCanceledException)
        {
            return new UnidadResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si la unidad fue retornada a operativa." };
        }
        catch (Exception ex)
        {
            return new UnidadResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }
}
