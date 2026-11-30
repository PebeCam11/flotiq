using Flotiq.Application.DTOs.Flota;
using Flotiq.Application.Interfaces;

namespace Flotiq.Application.Services;

public class FlotaService
{
    private readonly IFlotaRepository _flotaRepository;

    public FlotaService(IFlotaRepository flotaRepository)
    {
        _flotaRepository = flotaRepository;
    }

    public Task<UnidadPagedDto> ListarUnidadesAsync(string? estado, string? estadoOperacion, int? id, string? codigo, string? marca, string? modelo, int? pagina, int? tamano, int? idTipoUnidad = null, CancellationToken ct = default)
        => _flotaRepository.ListarUnidadesAsync(estado, estadoOperacion, id, codigo, marca, modelo, pagina, tamano, idTipoUnidad, ct);

    public async Task<UnidadResultDto> CrearUnidadAsync(CrearUnidadDto dto, CancellationToken ct = default)
        => await _flotaRepository.CrearUnidadAsync(dto, ct);

    public async Task<UnidadResultDto> EditarUnidadAsync(EditarUnidadDto dto, CancellationToken ct = default)
        => await _flotaRepository.EditarUnidadAsync(dto, ct);

    public async Task<UnidadResultDto> ActualizarEstadoAsync(UpdEstadoUnidadDto dto, CancellationToken ct = default)
        => await _flotaRepository.ActualizarEstadoAsync(dto, ct);

    public async Task<UnidadResultDto> IngresoTallerAsync(IngresoTallerDto dto, CancellationToken ct = default)
        => await _flotaRepository.IngresoTallerAsync(dto, ct);

    public async Task<UnidadResultDto> RetornoOperativaAsync(RetornoOperativaDto dto, CancellationToken ct = default)
        => await _flotaRepository.RetornoOperativaAsync(dto, ct);

    public async Task<IEnumerable<ReservaALiberarDto>> ListarReservasALiberarAsync(int idUnidad, CancellationToken ct = default)
        => await _flotaRepository.ListarReservasALiberarAsync(idUnidad, ct);

    public async Task<IEnumerable<BitaMantDto>> ListarBitaMantAsync(int idUnidad, CancellationToken ct = default)
        => await _flotaRepository.ListarBitaMantAsync(idUnidad, ct);
}
