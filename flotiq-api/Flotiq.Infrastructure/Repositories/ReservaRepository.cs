using System.Data;
using Flotiq.Application.DTOs.Reserva;
using Flotiq.Application.Interfaces;
using Flotiq.Infrastructure.Data;
using Dapper;
using Npgsql;
using NpgsqlTypes;

namespace Flotiq.Infrastructure.Repositories;

public class ReservaRepository : IReservaRepository
{
    private readonly DbConnectionFactory _db;

    public ReservaRepository(DbConnectionFactory db)
    {
        _db = db;
    }

    public async Task<IEnumerable<HorarioDto>> ListarHorariosAsync(DateOnly fecha, string rol, short capacidad, int idTipoUnidad, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        var results = await conn.QueryAsync<SpHorarioResult>(new CommandDefinition(
            "SELECT * FROM fn_ListHorariosDisponibles(@FechaSeleccionada::date, @Rol, @Capacidad, @IdTipoUnidad)",
            new { FechaSeleccionada = fecha.ToDateTime(TimeOnly.MinValue), Rol = rol, Capacidad = capacidad, IdTipoUnidad = idTipoUnidad },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));

        return results
            .Where(r => r.Hora.HasValue)
            .Select(r => new HorarioDto { Hora = r.Hora!.Value, Estado = r.Estado ?? "disponible" });
    }

    public async Task<IEnumerable<HorarioDto>> ListarHorariosReprogramacionAsync(DateOnly fecha, string rol, short capacidad, int idReserva, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();

        var results = await conn.QueryAsync<SpHorarioResult>(new CommandDefinition(
            "SELECT * FROM fn_ListHorariosReprogramacion(@FechaSeleccionada::date, @Rol, @Capacidad, @IdReserva)",
            new { FechaSeleccionada = fecha.ToDateTime(TimeOnly.MinValue), Rol = rol, Capacidad = capacidad, IdReserva = idReserva },
            commandType: CommandType.Text,
            cancellationToken: ct
        ));

        return results
            .Where(r => r.Hora.HasValue)
            .Select(r => new HorarioDto { Hora = r.Hora!.Value, Estado = r.Estado ?? "disponible" });
    }


   public async Task<ValidarHorarioResultDto> ValidarHorarioAsync(CrearReservaDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_FechaServicio",        dto.FechaServicio.ToDateTime(TimeOnly.MinValue), DbType.Date);
            p.Add("_HoraInicio",           dto.HoraInicio.ToTimeSpan(),                    DbType.Time);
            p.Add("_HoraFin",              dto.HoraFin.ToTimeSpan(),                       DbType.Time);
            p.Add("_CapacidadRequerida",        dto.CapacidadRequerida,        DbType.Int16);
            p.Add("_IdTipoUnidad",         dto.IdTipoUnidad,         DbType.Int32);
            p.Add("_IdCliente",            dto.IdCliente,            DbType.Int32);
            p.Add("_IdOperador",           dto.IdOperador,           DbType.Int32);
            p.Add("_CreadoPor",            dto.CreadoPor,            DbType.Int32);
            p.Add("_DireccionOrigen",      dto.DireccionOrigen,      DbType.String);
            p.Add("_CoordLatOrigen",       dto.CoordLatOrigen,       DbType.String);
            p.Add("_CoordLonOrigen",       dto.CoordLonOrigen,       DbType.String);
            p.Add("_DireccionDestino",     dto.DireccionDestino,     DbType.String);
            p.Add("_CoordLatDestino",      dto.CoordLatDestino,      DbType.String);
            p.Add("_CoordLonDestino",      dto.CoordLonDestino,      DbType.String);
            p.Add("_DistanciaKm",          dto.DistanciaKm,          DbType.Decimal);
            p.Add("_TiempoEstimado",       dto.TiempoEstimado,       DbType.Int32);
            p.Add("_TiempoManiobra",       dto.TiempoManiobra,       DbType.Int32);
            p.Add("_TiempoRetorno",        dto.TiempoRetorno,        DbType.Int32);
            p.Add("_NroBloques",           dto.NroBloques,           DbType.Int32);
            p.Add("_CostoKm",              dto.CostoKm,              DbType.Decimal);
            p.Add("_CostoBase",            dto.CostoBase,            DbType.Decimal);
            p.Add("_TimerExpiracion",      dto.TimerExpiracion,      DbType.Int16);
            p.Add("_EstadoOperacion",      dto.EstadoOperacion,      DbType.String);
            p.Add("_EstadoAdministrativo", dto.EstadoAdministrativo, DbType.String);
            p.Add("_Estado",               dto.Estado,               DbType.String);
            p.Add("_FechaCreacion",        dto.FechaCreacion,        DbType.DateTime);
            p.Add("_Rol",                  dto.Rol,                  DbType.String);
            p.Add("_TipoHorario",          dto.TipoHorario,          DbType.String);
            p.Add("_Exitoso",        value: 0,    dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje",        value: "",   dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            p.Add("_HorasConflicto", value: null, dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            p.Add("_Id",             value: null, dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);

            await conn.ExecuteAsync(new CommandDefinition(
                @"CALL sp_ValidarHorario(
                    @_FechaServicio::date, @_HoraInicio::time, @_HoraFin::time,
                    @_CapacidadRequerida::smallint, @_IdTipoUnidad::integer, @_IdCliente::integer, @_IdOperador::integer, @_CreadoPor::integer,
                    @_DireccionOrigen::text, @_CoordLatOrigen::varchar, @_CoordLonOrigen::varchar,
                    @_DireccionDestino::text, @_CoordLatDestino::varchar, @_CoordLonDestino::varchar,
                    @_DistanciaKm::numeric, @_TiempoEstimado::integer, @_TiempoManiobra::integer,
                    @_TiempoRetorno::integer, @_NroBloques::integer, @_CostoKm::numeric, @_CostoBase::numeric,
                    @_TimerExpiracion::smallint, @_EstadoOperacion::varchar, @_EstadoAdministrativo::varchar,
                    @_Estado::varchar, @_FechaCreacion::timestamp, @_Rol::varchar, @_TipoHorario::varchar,
                    @_Exitoso, @_Mensaje, @_HorasConflicto, @_Id)",
                p, commandType: CommandType.Text, cancellationToken: ct));

            return new ValidarHorarioResultDto
            {
                Exitoso        = p.Get<int>("_Exitoso"),
                Mensaje        = p.Get<string>("_Mensaje"),
                HorasConflicto = p.Get<string?>("_HorasConflicto"),
                Id             = p.Get<int?>("_Id")
            };
        }
        catch (OperationCanceledException)
        {
            return new ValidarHorarioResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new ValidarHorarioResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<ValidarHorarioResultDto> CrearReservaAsync(ConfirmarReservaDto dto, CancellationToken ct = default)
    {
        using var conn = (NpgsqlConnection)_db.CreateConnection();
        await conn.OpenAsync(ct);

        try
        {
            var pExitoso        = new NpgsqlParameter("_Exitoso",        NpgsqlDbType.Integer) { Value = 0,            Direction = ParameterDirection.InputOutput };
            var pMensaje        = new NpgsqlParameter("_Mensaje",        NpgsqlDbType.Text)    { Value = "",           Direction = ParameterDirection.InputOutput };
            var pHorasConflicto = new NpgsqlParameter("_HorasConflicto", NpgsqlDbType.Text)    { Value = DBNull.Value, Direction = ParameterDirection.InputOutput };
            var pId             = new NpgsqlParameter("_Id",             NpgsqlDbType.Integer) { Value = DBNull.Value, Direction = ParameterDirection.InputOutput };

            using var cmd = new NpgsqlCommand("", conn);
            cmd.Parameters.AddWithValue("_IdTimerReserva", dto.IdTimerReserva);
            cmd.Parameters.AddWithValue("_Rol", dto.Rol);
            cmd.Parameters.Add(pExitoso);
            cmd.Parameters.Add(pMensaje);
            cmd.Parameters.Add(pHorasConflicto);
            cmd.Parameters.Add(pId);

            string itemsExpr;
            if (dto.Items.Count == 0)
            {
                itemsExpr = "ARRAY[]::tipo_item_servicio[]";
            }
            else
            {
                var rows = new List<string>();
                for (int i = 0; i < dto.Items.Count; i++)
                {
                    var v = dto.Items[i];
                    cmd.Parameters.AddWithValue($"_v_tipo_{i}",  (object?)v.Tipo        ?? DBNull.Value);
                    cmd.Parameters.AddWithValue($"_v_ident_{i}", (object?)v.Identificador       ?? DBNull.Value);
                    cmd.Parameters.AddWithValue($"_v_desc_{i}",  (object?)v.Descripcion ?? DBNull.Value);
                    cmd.Parameters.AddWithValue($"_v_obs_{i}",   (object?)v.Observacion ?? DBNull.Value);
                    rows.Add($"ROW(@_v_tipo_{i}, @_v_ident_{i}, @_v_desc_{i}, @_v_obs_{i})::tipo_item_servicio");
                }
                itemsExpr = $"ARRAY[{string.Join(", ", rows)}]";
            }

            cmd.CommandText = $"CALL sp_CreateReserva(@_IdTimerReserva, {itemsExpr}, @_Rol, @_Exitoso, @_Mensaje, @_HorasConflicto, @_Id)";

            await cmd.ExecuteNonQueryAsync(ct);

            return new ValidarHorarioResultDto
            {
                Exitoso        = (int)pExitoso.Value!,
                Mensaje        = (string)pMensaje.Value!,
                HorasConflicto = pHorasConflicto.Value == DBNull.Value ? null : (string)pHorasConflicto.Value,
                Id             = pId.Value == DBNull.Value ? null : (int?)pId.Value
            };
        }
        catch (OperationCanceledException)
        {
            return new ValidarHorarioResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new ValidarHorarioResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<ValidarHorarioResultDto> EliminarTimerAsync(int idTimer, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_Id",      idTimer, DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_DeleteTimerReserva(@_Id::integer, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new ValidarHorarioResultDto
            {
                Exitoso = p.Get<int>("_Exitoso"),
                Mensaje = p.Get<string>("_Mensaje")
            };
        }
        catch (OperationCanceledException)
        {
            return new ValidarHorarioResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new ValidarHorarioResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }


    private class SpHorarioResult
    {
        public TimeSpan? Hora    { get; set; }
        public string?   Estado  { get; set; }
        public int?      Exitoso { get; set; }
        public string?   Mensaje { get; set; }
    }
}
