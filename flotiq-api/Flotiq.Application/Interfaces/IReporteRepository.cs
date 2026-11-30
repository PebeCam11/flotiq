using Flotiq.Application.DTOs.Reporte;

namespace Flotiq.Application.Interfaces;

public interface IReporteRepository
{
    Task<ReportePagedDto> ListarReportesAsync(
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
        CancellationToken ct = default);

    Task<ReporteResultDto> UpdEstadoAdministrativoAsync(UpdEstadoAdministrativoDto dto, CancellationToken ct = default);
    Task<ReporteResultDto> RegistrarPagoAsync(RegistrarPagoDto dto, CancellationToken ct = default);
    Task<PagoReservaDto?>  ObtenerPagoAsync(int idReserva, int? idCliente, CancellationToken ct = default);
    Task<ReporteResultDto> SolicitarDevolucionAsync(SolicitarDevolucionDto dto, CancellationToken ct = default);
    Task<ReporteResultDto> ResolverDevolucionAsync(ResolverDevolucionDto dto, CancellationToken ct = default);
}
