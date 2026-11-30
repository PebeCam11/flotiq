using Flotiq.Application.DTOs.TipoUnidad;

namespace Flotiq.Application.Interfaces;

public interface ITipoUnidadRepository
{
    Task<IEnumerable<TipoUnidadDto>> ListarAsync(string? estado, CancellationToken ct = default);
    Task<TipoUnidadResultDto>        GuardarAsync(GuardarTipoUnidadDto dto, CancellationToken ct = default);
    Task<TipoUnidadResultDto>        ActualizarEstadoAsync(int id, string nuevoEstado, int actualizadoPor, CancellationToken ct = default);
}
