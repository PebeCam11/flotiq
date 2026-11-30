using Flotiq.Application.DTOs.Flota;

namespace Flotiq.Application.Interfaces;

public interface IFlotaRepository
{
    Task<UnidadPagedDto> ListarUnidadesAsync(string? estado, string? estadoOperacion, int? id, string? codigo, string? marca, string? modelo, int? pagina, int? tamano, int? idTipoUnidad = null, CancellationToken ct = default);
    Task<UnidadResultDto>         CrearUnidadAsync  (CrearUnidadDto dto, CancellationToken ct = default);
    Task<UnidadResultDto>         EditarUnidadAsync   (EditarUnidadDto dto,    CancellationToken ct = default);
    Task<UnidadResultDto>          ActualizarEstadoAsync (UpdEstadoUnidadDto     dto, CancellationToken ct = default);
    Task<UnidadResultDto>                   IngresoTallerAsync        (IngresoTallerDto    dto,    CancellationToken ct = default);
    Task<UnidadResultDto>                   RetornoOperativaAsync     (RetornoOperativaDto dto,    CancellationToken ct = default);
    Task<IEnumerable<ReservaALiberarDto>>   ListarReservasALiberarAsync(int idUnidad,                CancellationToken ct = default);
    Task<IEnumerable<BitaMantDto>>          ListarBitaMantAsync       (int idUnidad,                CancellationToken ct = default);
}
