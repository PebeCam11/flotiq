using Flotiq.Application.DTOs.TipoUnidad;
using Flotiq.Application.Interfaces;

namespace Flotiq.Application.Services;

public class TipoUnidadService
{
    private readonly ITipoUnidadRepository _tipoUnidadRepository;

    public TipoUnidadService(ITipoUnidadRepository tipoUnidadRepository)
    {
        _tipoUnidadRepository = tipoUnidadRepository;
    }

    public Task<IEnumerable<TipoUnidadDto>> ListarAsync(string? estado, CancellationToken ct = default)
        => _tipoUnidadRepository.ListarAsync(estado, ct);

    public Task<TipoUnidadResultDto> GuardarAsync(GuardarTipoUnidadDto dto, CancellationToken ct = default)
    {
        var claves = dto.EsquemaAtributos.Select(a => a.Clave.Trim().ToLowerInvariant()).ToList();
        if (claves.Count != claves.Distinct().Count())
            return Task.FromResult(new TipoUnidadResultDto { Exitoso = 0, Mensaje = "Las claves de los atributos personalizados no pueden repetirse." });

        return _tipoUnidadRepository.GuardarAsync(dto, ct);
    }

    public Task<TipoUnidadResultDto> ActualizarEstadoAsync(int id, string nuevoEstado, int actualizadoPor, CancellationToken ct = default)
        => _tipoUnidadRepository.ActualizarEstadoAsync(id, nuevoEstado, actualizadoPor, ct);
}
