using Flotiq.Application.DTOs.Reporte;
using Flotiq.Application.Interfaces;

namespace Flotiq.Application.Services;

public class ReporteService
{
    private readonly IReporteRepository _reporteRepository;

    public ReporteService(IReporteRepository reporteRepository)
    {
        _reporteRepository = reporteRepository;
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
        => await _reporteRepository.ListarReportesAsync(
            id, idCliente, fechaDesde, fechaHasta, estadoOperacion, estadoAdministrativo, codigo, empresa, pagina, tamano, estadoDevolucion, ct);

    public async Task<ReporteResultDto> UpdEstadoAdministrativoAsync(UpdEstadoAdministrativoDto dto, CancellationToken ct = default)
        => await _reporteRepository.UpdEstadoAdministrativoAsync(dto, ct);

    public Task<ReporteResultDto> RegistrarPagoAsync(RegistrarPagoDto dto, CancellationToken ct = default)
        => _reporteRepository.RegistrarPagoAsync(dto, ct);

    public Task<PagoReservaDto?> ObtenerPagoAsync(int idReserva, int? idCliente, CancellationToken ct = default)
        => _reporteRepository.ObtenerPagoAsync(idReserva, idCliente, ct);

    public Task<ReporteResultDto> SolicitarDevolucionAsync(SolicitarDevolucionDto dto, CancellationToken ct = default)
        => _reporteRepository.SolicitarDevolucionAsync(dto, ct);

    public Task<ReporteResultDto> ResolverDevolucionAsync(ResolverDevolucionDto dto, CancellationToken ct = default)
        => _reporteRepository.ResolverDevolucionAsync(dto, ct);
}
