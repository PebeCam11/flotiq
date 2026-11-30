using Flotiq.Application.DTOs.Comun;
using Flotiq.Application.DTOs.Operador;

namespace Flotiq.Application.Interfaces;

public interface IOperadorRepository
{
    Task<OperadorPagedDto> ListarOperadoresAsync(string? estado, int? id, string? nombreCompleto, string? nroLicencia, int? pagina, int? tamano, CancellationToken ct = default);
    Task<DispOperadorDto>              ObtenerDispOperadorAsync(int idOperador, CancellationToken ct = default);
    Task<DispResultDto>                GuardarDispOperadorAsync(AsignarDispOperadorDto dto, CancellationToken ct = default);
    Task<OperadorResultDto>            CrearOperadorAsync(CrearOperadorDto dto, CancellationToken ct = default);
    Task<OperadorResultDto>            ActualizarEstadoAsync(int idOperador, UpdEstadoOperadorDto dto, CancellationToken ct = default);
    Task<OperadorResultDto>                 EditarOperadorAsync(EditarOperadorDto dto, CancellationToken ct = default);
    Task<IEnumerable<ProxServOperadorDto>> ObtenerProxServAsync(int idOperador, CancellationToken ct = default);
    Task<IEnumerable<HistorialEstadoDto>>  ListarHistorialEstadoAsync(int idOperador, CancellationToken ct = default);
}
