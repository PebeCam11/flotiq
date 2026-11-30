using Flotiq.Application.DTOs.Empresa;

namespace Flotiq.Application.Interfaces;

public interface IEmpresaRepository
{
    Task<ConfiguracionEmpresaDto?> ObtenerConfiguracionAsync(CancellationToken ct = default);
    Task<EmpresaResultDto>         ActualizarConfiguracionAsync(int id, UpdConfiguracionEmpresaDto dto, int actualizadoPor, CancellationToken ct = default);
}
