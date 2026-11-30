using System.Data;
using Flotiq.Application.DTOs.Reporte;
using Flotiq.Application.Interfaces;
using Flotiq.Infrastructure.Data;
using Dapper;

namespace Flotiq.Infrastructure.Repositories;

public class ReporteRepository : IReporteRepository
{
    private readonly DbConnectionFactory _db;

    public ReporteRepository(DbConnectionFactory db)
    {
        _db = db;
    }

    public async Task<ReportePagedDto> ListarReportesAsync(
        int?    id,
        int?    idCliente,
        string? fechaDesde,
        string? fechaHasta,
        string? estadoOperacion,
        string? estadoAdministrativo,
        string? codigo,
        string? empresa,
        int?    pagina,
        int?    tamano,
        string? estadoDevolucion,
        CancellationToken ct = default)
    {
        using var conn  = _db.CreateConnection();
        var       param = new
        {
            Id                   = id,
            IdCliente            = idCliente,
            FechaDesde           = string.IsNullOrWhiteSpace(fechaDesde)           ? null : fechaDesde,
            FechaHasta           = string.IsNullOrWhiteSpace(fechaHasta)           ? null : fechaHasta,
            EstadoOperacion      = string.IsNullOrWhiteSpace(estadoOperacion)      ? null : estadoOperacion,
            EstadoAdministrativo = string.IsNullOrWhiteSpace(estadoAdministrativo) ? null : estadoAdministrativo,
            Codigo                = string.IsNullOrWhiteSpace(codigo)                ? null : codigo,
            Empresa              = string.IsNullOrWhiteSpace(empresa)              ? null : empresa,
            Pagina               = pagina,
            Tamano               = tamano,
            EstadoDevolucion     = string.IsNullOrWhiteSpace(estadoDevolucion)     ? null : estadoDevolucion,
        };

        using var multi = await conn.QueryMultipleAsync(new CommandDefinition(
            """
            SELECT * FROM fn_ReporteServicios(@Id, @IdCliente, @FechaDesde::date, @FechaHasta::date, @EstadoOperacion, @EstadoAdministrativo, @Codigo, @Empresa, @Pagina, @Tamano, @EstadoDevolucion);
            SELECT
                COUNT(*)                                                                                          AS Total,
                COUNT(*) FILTER (WHERE "Estado" = 'Finalizado')                                                  AS Finalizados,
                COUNT(*) FILTER (WHERE "Estado" = 'Cancelado')                                                   AS Cancelados,
                COALESCE(SUM(CASE WHEN "Estado" = 'Finalizado' THEN "Costo" ELSE 0 END), 0)                     AS MontoTotal,
                COUNT(*) FILTER (WHERE "EstadoAdministrativo" = 'Pendiente' AND "Estado" = 'Finalizado')        AS Pendientes,
                COUNT(*) FILTER (WHERE "EstadoAdministrativo" = 'Pagado')                                        AS Pagados,
                COUNT(*) FILTER (WHERE "EstadoDevolucion" = 'SOLICITADA')                                        AS DevolucionesPendientes
            FROM fn_ReporteServicios(@Id, @IdCliente, @FechaDesde::date, @FechaHasta::date, @EstadoOperacion, @EstadoAdministrativo, @Codigo, @Empresa, NULL, NULL, @EstadoDevolucion);
            """,
            param,
            commandType: CommandType.Text,
            cancellationToken: ct
        ));

        var datos = (await multi.ReadAsync<ReporteDto>()).ToList();
        var (total, finalizados, cancelados, montoTotal, pendientes, pagados, devoluciones) =
            await multi.ReadFirstOrDefaultAsync<(long, long, long, decimal, long, long, long)>();

        return new ReportePagedDto
        {
            Total       = total,
            Finalizados = finalizados,
            Cancelados  = cancelados,
            MontoTotal  = montoTotal,
            Pendientes  = pendientes,
            Pagados     = pagados,
            DevolucionesPendientes = devoluciones,
            Datos       = datos,
        };
    }

    public async Task<ReporteResultDto> UpdEstadoAdministrativoAsync(UpdEstadoAdministrativoDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_EstadoAdministrativo", dto.EstadoAdministrativo, DbType.String);
            p.Add("_IdReserva",            dto.IdReserva,            DbType.Int32);
            p.Add("_ActualizadoPor",       dto.ActualizadoPor,       DbType.Int32);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_UpdEstadoAdministrativo(@_EstadoAdministrativo, @_IdReserva, @_ActualizadoPor, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new ReporteResultDto { Exitoso = p.Get<int>("_Exitoso"), Mensaje = p.Get<string>("_Mensaje") };
        }
        catch (OperationCanceledException)
        {
            return new ReporteResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el estado fue actualizado." };
        }
        catch (Exception ex)
        {
            return new ReporteResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<ReporteResultDto> RegistrarPagoAsync(RegistrarPagoDto dto, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            p.Add("_IdReserva",  dto.IdReserva,  DbType.Int32);
            p.Add("_Pagado",     dto.Pagado,     DbType.Boolean);
            p.Add("_Referencia", dto.Referencia, DbType.String);
            p.Add("_IdCliente",  dto.IdCliente,  DbType.Int32);
            p.Add("_UsuarioId",  dto.UsuarioId,  DbType.Int32);
            p.Add("_Rol",        dto.Rol,        DbType.String);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);

            await conn.ExecuteAsync(new CommandDefinition(
                "CALL sp_RegistrarPago(@_IdReserva, @_Pagado, @_Referencia, @_IdCliente, @_UsuarioId, @_Rol, @_Exitoso, @_Mensaje)",
                p, commandType: CommandType.Text, cancellationToken: ct
            ));

            return new ReporteResultDto { Exitoso = p.Get<int>("_Exitoso"), Mensaje = p.Get<string>("_Mensaje") };
        }
        catch (OperationCanceledException)
        {
            return new ReporteResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el pago fue registrado." };
        }
        catch (Exception ex)
        {
            return new ReporteResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }

    public async Task<PagoReservaDto?> ObtenerPagoAsync(int idReserva, int? idCliente, CancellationToken ct = default)
    {
        using var conn = _db.CreateConnection();
        return await conn.QueryFirstOrDefaultAsync<PagoReservaDto>(new CommandDefinition(
            "SELECT * FROM fn_PagoReserva(@IdReserva, @IdCliente)",
            new { IdReserva = idReserva, IdCliente = idCliente },
            commandType: CommandType.Text, cancellationToken: ct
        ));
    }

    public Task<ReporteResultDto> SolicitarDevolucionAsync(SolicitarDevolucionDto dto, CancellationToken ct = default)
        => EjecutarAsync("CALL sp_SolicitarDevolucion(@_IdReserva, @_IdCliente, @_Motivo, @_UsuarioId, @_Exitoso, @_Mensaje)", p =>
        {
            p.Add("_IdReserva", dto.IdReserva, DbType.Int32);
            p.Add("_IdCliente", dto.IdCliente, DbType.Int32);
            p.Add("_Motivo",    dto.Motivo,    DbType.String);
            p.Add("_UsuarioId", dto.UsuarioId, DbType.Int32);
        }, ct);

    public Task<ReporteResultDto> ResolverDevolucionAsync(ResolverDevolucionDto dto, CancellationToken ct = default)
        => EjecutarAsync("CALL sp_ResolverDevolucion(@_IdReserva, @_Aprobar, @_Observacion, @_UsuarioId, @_Exitoso, @_Mensaje)", p =>
        {
            p.Add("_IdReserva",   dto.IdReserva,   DbType.Int32);
            p.Add("_Aprobar",     dto.Aprobar,     DbType.Boolean);
            p.Add("_Observacion", dto.Observacion, DbType.String);
            p.Add("_UsuarioId",   dto.UsuarioId,   DbType.Int32);
        }, ct);

    /// <summary>Ejecuta un procedimiento con los INOUT estándar _Exitoso / _Mensaje.</summary>
    private async Task<ReporteResultDto> EjecutarAsync(string sql, Action<DynamicParameters> parametros, CancellationToken ct)
    {
        using var conn = _db.CreateConnection();
        try
        {
            var p = new DynamicParameters();
            parametros(p);
            p.Add("_Exitoso", value: 0,  dbType: DbType.Int32,  direction: ParameterDirection.InputOutput);
            p.Add("_Mensaje", value: "", dbType: DbType.String, direction: ParameterDirection.InputOutput, size: 500);
            await conn.ExecuteAsync(new CommandDefinition(sql, p, commandType: CommandType.Text, cancellationToken: ct));
            return new ReporteResultDto { Exitoso = p.Get<int>("_Exitoso"), Mensaje = p.Get<string>("_Mensaje") };
        }
        catch (OperationCanceledException)
        {
            return new ReporteResultDto { Exitoso = 2, Mensaje = "La operación tardó demasiado. Verifique si el cambio fue aplicado." };
        }
        catch (Exception ex)
        {
            return new ReporteResultDto { Exitoso = 0, Mensaje = ex.Message };
        }
    }
}
