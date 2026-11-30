using System.Data;
using Flotiq.Application.DTOs.Operacion;
using Flotiq.Application.DTOs.Reserva;
using Flotiq.Application.Interfaces;
using Flotiq.Infrastructure.Data;
using Dapper;

namespace Flotiq.Infrastructure.Repositories;

public class OperacionRepository : IOperacionRepository
{
    private readonly DbConnectionFactory _db;

    public OperacionRepository(DbConnectionFactory db)
    {
        _db = db;
    }

    public async Task<ReservaPagedDto> ListarReservasAsync(string? estadoOperacion, int? id, DateOnly? fechaInicio, DateOnly? fechaFin, int? idOperador, int? idUnidad, string? estadoAdministrativo, int? idCliente, int? pagina, int? tamano, string? direccion, string? nombreOperador, string? codigoUnidad, string? nombreCliente, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        var param = new DynamicParameters();
        param.Add("EstadoOperacion",      estadoOperacion, DbType.String);
        param.Add("Id",                   id);
        param.Add("FechaInicio",          fechaInicio?.ToDateTime(TimeOnly.MinValue), DbType.Date);
        param.Add("FechaFin",             fechaFin?.ToDateTime(TimeOnly.MinValue),    DbType.Date);
        param.Add("IdOperador",           idOperador);
        param.Add("IdUnidad",               idUnidad);
        param.Add("EstadoAdministrativo", estadoAdministrativo);
        param.Add("IdCliente",            idCliente);
        param.Add("Pagina",               pagina);
        param.Add("Tamano",               tamano);
        param.Add("Direccion",            string.IsNullOrWhiteSpace(direccion)       ? null : direccion,       DbType.String);
        param.Add("NombreOperador",       string.IsNullOrWhiteSpace(nombreOperador)  ? null : nombreOperador,  DbType.String);
        param.Add("CodigoUnidad",            string.IsNullOrWhiteSpace(codigoUnidad)       ? null : codigoUnidad,       DbType.String);
        param.Add("NombreCliente",        string.IsNullOrWhiteSpace(nombreCliente)   ? null : nombreCliente,   DbType.String);

        using var multi = await conn.QueryMultipleAsync(new CommandDefinition(
            """
            SELECT * FROM fn_ListReservas(@EstadoOperacion, @Id, @FechaInicio, @FechaFin, @IdOperador, @IdUnidad, @EstadoAdministrativo, @IdCliente, @Pagina, @Tamano, @Direccion, @NombreOperador, @CodigoUnidad, @NombreCliente);
            SELECT
                COUNT(*)                                                                                                          AS Total,
                COUNT(*) FILTER (WHERE "EstadoOperacion" = 'RESERVADO')                                                           AS TotalReservado,
                COUNT(*) FILTER (WHERE "EstadoOperacion" = 'ASIGNADO')                                                            AS TotalAsignado,
                COUNT(*) FILTER (WHERE "EstadoOperacion" = 'ENCURSO')                                                             AS TotalEnCurso,
                COALESCE(SUM("Costo") FILTER (WHERE "EstadoAdministrativo" = 'PENDIENTE'), 0)                     AS MontoPendiente,
                COALESCE(SUM("Costo") FILTER (WHERE "EstadoAdministrativo" = 'PAGADO'), 0)                                        AS MontoLiquidado
            FROM fn_ListReservas(@EstadoOperacion, @Id, @FechaInicio, @FechaFin, @IdOperador, @IdUnidad, @EstadoAdministrativo, @IdCliente, NULL, NULL, @Direccion, @NombreOperador, @CodigoUnidad, @NombreCliente);
            """,
            param,
            commandType: CommandType.Text,
            cancellationToken: ct
        ));

        var datos  = (await multi.ReadAsync<ReservaDto>()).ToList();
        var (total, totalReservado, totalAsignado, totalEnCurso, montoPendiente, montoLiquidado) =
            await multi.ReadFirstOrDefaultAsync<(long, int, int, int, decimal, decimal)>();

        return new ReservaPagedDto
        {
            Total          = total,
            TotalReservado = totalReservado,
            TotalAsignado  = totalAsignado,
            TotalEnCurso   = totalEnCurso,
            MontoPendiente = montoPendiente,
            MontoLiquidado = montoLiquidado,
            Datos          = datos,
        };
    }

    public async Task<OperacionResultDto> IniciarReservaAsync(IniciarReservaDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdReserva",      dto.IdReserva,      DbType.Int32);
            p.Add("_ActualizadoPor", dto.ActualizadoPor, DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje",  value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_ActualizarEnCursoReserva(@_IdReserva, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new OperacionResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje")
            };
        }
        catch (OperationCanceledException)
        {
            return new OperacionResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new OperacionResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<OperacionResultDto> FinalizarReservaAsync(FinalizarReservaDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdReserva",      dto.IdReserva,      DbType.Int32);
            p.Add("_ActualizadoPor", dto.ActualizadoPor, DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje",  value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_FinalizarServicio(@_IdReserva, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new OperacionResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje")
            };
        }
        catch (OperationCanceledException)
        {
            return new OperacionResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new OperacionResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<OperacionResultDto> CancelarReservaAsync(CancelarServicioDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_Id",                dto.Id,                DbType.Int32);
            p.Add("_MotivoCancelacion", dto.MotivoCancelacion, DbType.String);
            p.Add("_ActualizadoPor",    dto.ActualizadoPor,    DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje",  value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_CancelarReserva(@_Id, @_MotivoCancelacion, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new OperacionResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje")
            };
        }
        catch (OperationCanceledException)
        {
            return new OperacionResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new OperacionResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<(IEnumerable<UnidadCandidatoDto> unidades, IEnumerable<OperadorCandidatoDto> operadores)> ObtenerCandidatosAsync(int idReserva, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        var unidades = await conn.QueryAsync<UnidadCandidatoDto>(new CommandDefinition(
            "SELECT * FROM fn_SugerirAsignacion_Unidades(@IdReserva)",
            new { IdReserva = idReserva },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));

        var operadores = await conn.QueryAsync<OperadorCandidatoDto>(new CommandDefinition(
            "SELECT * FROM fn_SugerirAsignacion_Operadores(@IdReserva)",
            new { IdReserva = idReserva },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));

        return (unidades, operadores);
    }

    public async Task<OperacionResultDto> AsignarReservaAsync(AsignarServicioDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdReserva",      dto.IdReserva,      DbType.Int32);
            p.Add("_IdUnidad",         dto.IdUnidad,         DbType.Int32);
            p.Add("_IdOperador",     dto.IdOperador,     DbType.Int32);
            p.Add("_ActualizadoPor", dto.ActualizadoPor, DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje",  value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_AsignarServicio(@_IdReserva, @_IdUnidad, @_IdOperador, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new OperacionResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje")
            };
        }
        catch (OperationCanceledException)
        {
            return new OperacionResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new OperacionResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<OperacionResultDto> ReprogramarReservaAsync(ReprogramarServicioDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var horaInicio = TimeSpan.Parse(dto.NuevaHoraInicio);

            var p = new DynamicParameters();
            p.Add("_IdReserva",       dto.IdReserva,       DbType.Int32);
            p.Add("_NuevaFecha",      dto.NuevaFecha.Date, DbType.Date);
            p.Add("_NuevaHoraInicio", horaInicio,          DbType.Time);
            p.Add("_NuevoNroBloques", dto.NuevoNroBloques, DbType.Int32);
            p.Add("_ActualizadoPor",  dto.ActualizadoPor,  DbType.Int32);
            p.Add("_Rol",             dto.Rol,             DbType.String);
            p.Add("_Exitoso",        value: 0,    dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje",        value: "",   dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            p.Add("_HorasConflicto", value: null, dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                @"CALL sp_ReprogramarReserva(
                    @_IdReserva, @_NuevaFecha::date, @_NuevaHoraInicio::time,
                    @_NuevoNroBloques, @_ActualizadoPor, @_Rol,
                    @_Exitoso, @_Mensaje, @_HorasConflicto)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new OperacionResultDto
            {
                Exitoso        = p.Get<int>("_Exitoso"),
                Mensaje        = p.Get<string>("_Mensaje"),
                HorasConflicto = p.Get<string?>("_HorasConflicto")
            };
        }
        catch (OperationCanceledException)
        {
            return new OperacionResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new OperacionResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<(string latOrigen, string lonOrigen)?> ObtenerOrigenReservaAsync(int idReserva, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        var result = await conn.QueryFirstOrDefaultAsync<OrigenReserva>(new CommandDefinition(
            @"SELECT ""CoordLatOrigen"", ""CoordLonOrigen"" FROM ""Reserva"" WHERE ""Id"" = @Id",
            new { Id = idReserva },
            cancellationToken: ct
        ));

        if (result is null) return null;
        return (result.CoordLatOrigen, result.CoordLonOrigen);
    }

    public async Task<IEnumerable<short>> ListarCapacidadesUnidadesAsync(int? idTipoUnidad = null, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        return await conn.QueryAsync<short>(new CommandDefinition(
            "SELECT * FROM fn_ListCapacidadesUnidades(@IdTipoUnidad)",
            new { IdTipoUnidad = idTipoUnidad },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));
    }

    public async Task<IEnumerable<DisponibilidadUnidadDto>> ObtenerDisponibilidadUnidadesAsync(DateOnly fechaServicio, short? capacidad, int? idTipoUnidad = null, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        return await conn.QueryAsync<DisponibilidadUnidadDto>(new CommandDefinition(
            "SELECT * FROM fn_DisponibilidadUnidades(@FechaServicio::date, @Capacidad::smallint, @IdTipoUnidad::integer)",
            new { FechaServicio = fechaServicio.ToDateTime(TimeOnly.MinValue), Capacidad = (object?)capacidad ?? DBNull.Value, IdTipoUnidad = (object?)idTipoUnidad ?? DBNull.Value },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));
    }

    private class OrigenReserva
    {
        public string CoordLatOrigen { get; set; } = string.Empty;
        public string CoordLonOrigen { get; set; } = string.Empty;
    }

}
