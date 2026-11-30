using Flotiq.Application.DTOs.Configuracion;
using Flotiq.Application.Interfaces;

namespace Flotiq.Application.Services;

public class ConfiguracionService
{
    private readonly IConfiguracionRepository _configuracionRepository;

    public ConfiguracionService(IConfiguracionRepository configuracionRepository)
    {
        _configuracionRepository = configuracionRepository;
    }

    public async Task<TarifaDto?> ObtenerTarifarioGlobalAsync(CancellationToken ct = default)
        => await _configuracionRepository.ObtenerTarifarioGlobalAsync(ct);

    public async Task<ParametroDto?> ObtenerParametroOperativoAsync(CancellationToken ct = default)
        => await _configuracionRepository.ObtenerParametroOperativoAsync(ct);

    public async Task<ConfigResultDto> ActualizarReservaClienteOnAsync(int id, bool value, int actualizadoPor, CancellationToken ct = default)
        => await _configuracionRepository.ActualizarReservaClienteOnAsync(id, value, actualizadoPor, ct);

    public async Task<ConfigResultDto> ActualizarTarifarioGlobalAsync(UpdTarifarioDto dto, int actualizadoPor, CancellationToken ct = default)
        => await _configuracionRepository.ActualizarTarifarioGlobalAsync(dto, actualizadoPor, ct);

    public async Task<ConfigResultDto> ActualizarParametroOperativoAsync(UpdParametroDto dto, int actualizadoPor, CancellationToken ct = default)
        => await _configuracionRepository.ActualizarParametroOperativoAsync(dto, actualizadoPor, ct);
}
