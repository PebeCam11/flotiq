using Flotiq.Application.DTOs.Comun;
using Flotiq.Application.DTOs.Operador;
using Flotiq.Application.Interfaces;

namespace Flotiq.Application.Services;

public class OperadorService
{
    private readonly IOperadorRepository _repo;

    public OperadorService(IOperadorRepository repo)
    {
        _repo = repo;
    }

    public Task<OperadorPagedDto> ListarOperadoresAsync(string? estado, int? id, string? nombreCompleto, string? nroLicencia, int? pagina, int? tamano, CancellationToken ct = default)
        => _repo.ListarOperadoresAsync(estado, id, nombreCompleto, nroLicencia, pagina, tamano, ct);

    public Task<DispOperadorDto> ObtenerDispOperadorAsync(int idOperador, CancellationToken ct = default)
        => _repo.ObtenerDispOperadorAsync(idOperador, ct);

    public Task<DispResultDto> GuardarDispOperadorAsync(AsignarDispOperadorDto dto, CancellationToken ct = default)
        => _repo.GuardarDispOperadorAsync(dto, ct);

    public Task<OperadorResultDto> CrearOperadorAsync(CrearOperadorDto dto, CancellationToken ct = default)
        => _repo.CrearOperadorAsync(dto, ct);

    public Task<OperadorResultDto> ActualizarEstadoAsync(int idOperador, UpdEstadoOperadorDto dto, CancellationToken ct = default)
        => _repo.ActualizarEstadoAsync(idOperador, dto, ct);

    public Task<OperadorResultDto> EditarOperadorAsync(EditarOperadorDto dto, CancellationToken ct = default)
        => _repo.EditarOperadorAsync(dto, ct);

    public Task<IEnumerable<ProxServOperadorDto>> ObtenerProxServAsync(int idOperador, CancellationToken ct = default)
        => _repo.ObtenerProxServAsync(idOperador, ct);

    public Task<IEnumerable<HistorialEstadoDto>> ListarHistorialEstadoAsync(int idOperador, CancellationToken ct = default)
        => _repo.ListarHistorialEstadoAsync(idOperador, ct);
}
