using Flotiq.Application.DTOs.Operacion;
using Flotiq.Application.DTOs.Reserva;

namespace Flotiq.Application.Interfaces;

public interface IOperacionRepository
{
    Task<ReservaPagedDto> ListarReservasAsync(string? estadoOperacion, int? id, DateOnly? fechaInicio, DateOnly? fechaFin, int? idOperador, int? idUnidad, string? estadoAdministrativo, int? idCliente, int? pagina, int? tamano, string? direccion, string? nombreOperador, string? codigoUnidad, string? nombreCliente, CancellationToken ct = default);
    Task<OperacionResultDto> IniciarReservaAsync(IniciarReservaDto dto, CancellationToken ct = default);
    Task<OperacionResultDto> FinalizarReservaAsync(FinalizarReservaDto dto, CancellationToken ct = default);
    Task<OperacionResultDto> CancelarReservaAsync(CancelarServicioDto dto, CancellationToken ct = default);
    Task<(IEnumerable<UnidadCandidatoDto> unidades, IEnumerable<OperadorCandidatoDto> operadores)> ObtenerCandidatosAsync(int idReserva, CancellationToken ct = default);
    Task<(string latOrigen, string lonOrigen)?> ObtenerOrigenReservaAsync(int idReserva, CancellationToken ct = default);
    Task<OperacionResultDto> AsignarReservaAsync(AsignarServicioDto dto, CancellationToken ct = default);
    Task<OperacionResultDto> ReprogramarReservaAsync(ReprogramarServicioDto dto, CancellationToken ct = default);
    Task<IEnumerable<short>> ListarCapacidadesUnidadesAsync(int? idTipoUnidad = null, CancellationToken ct = default);
    Task<IEnumerable<DisponibilidadUnidadDto>> ObtenerDisponibilidadUnidadesAsync(DateOnly fechaServicio, short? capacidad, int? idTipoUnidad = null, CancellationToken ct = default);
}
