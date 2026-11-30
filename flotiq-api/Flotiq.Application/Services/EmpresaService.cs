using Flotiq.Application.DTOs.Empresa;
using Flotiq.Application.Interfaces;

namespace Flotiq.Application.Services;

public class EmpresaService
{
    /// <summary>Términos por defecto; la configuración de la empresa solo sobrescribe los que define.</summary>
    public static readonly IReadOnlyDictionary<string, string> TerminologiaBase = new Dictionary<string, string>
    {
        ["unidad"] = "Unidad",            ["unidades"] = "Unidades",
        ["operador"] = "Operador",        ["operadores"] = "Operadores",
        ["cliente"] = "Cliente",          ["clientes"] = "Clientes",
        ["servicio"] = "Servicio",        ["servicios"] = "Servicios",
        ["item"] = "Ítem",                ["items"] = "Ítems",
        ["identificadorItem"] = "Identificador",
        ["codigoUnidad"] = "Código / Placa",
        ["documentoUnidad"] = "Seguro / SOAT",
        ["mantenimiento"] = "Mantenimiento",
        ["lecturaMantenimiento"] = "Kilometraje",
        ["capacidad"] = "Capacidad",
        ["origen"] = "Origen",            ["destino"] = "Destino",
        ["licencia"] = "Licencia",
    };

    /// <summary>Módulos por defecto (todos activos).</summary>
    public static readonly IReadOnlyDictionary<string, bool> ModulosBase = new Dictionary<string, bool>
    {
        ["reservaCliente"] = true, ["itemsServicio"] = true, ["mantenimiento"] = true,
        ["cobranzas"] = true,      ["geocerca"] = true,      ["tarifaPorKm"] = true,
        ["destinoRequerido"] = true,
    };

    private readonly IEmpresaRepository _empresaRepository;

    public EmpresaService(IEmpresaRepository empresaRepository)
    {
        _empresaRepository = empresaRepository;
    }

    public async Task<ConfiguracionEmpresaDto> ObtenerConfiguracionAsync(CancellationToken ct = default)
    {
        var config = await _empresaRepository.ObtenerConfiguracionAsync(ct) ?? new ConfiguracionEmpresaDto();

        config.Terminologia = Combinar(TerminologiaBase, config.Terminologia);
        config.Modulos      = Combinar(ModulosBase, config.Modulos);
        return config;
    }

    public Task<EmpresaResultDto> ActualizarConfiguracionAsync(int id, UpdConfiguracionEmpresaDto dto, int actualizadoPor, CancellationToken ct = default)
    {
        // Solo se guardan claves conocidas para evitar basura en la configuración
        dto.Terminologia = dto.Terminologia
            .Where(kv => TerminologiaBase.ContainsKey(kv.Key) && !string.IsNullOrWhiteSpace(kv.Value))
            .ToDictionary(kv => kv.Key, kv => kv.Value.Trim());
        dto.Modulos = dto.Modulos
            .Where(kv => ModulosBase.ContainsKey(kv.Key))
            .ToDictionary(kv => kv.Key, kv => kv.Value);
        dto.TiposItem = dto.TiposItem
            .Where(t => !string.IsNullOrWhiteSpace(t))
            .Select(t => t.Trim())
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToList();

        return _empresaRepository.ActualizarConfiguracionAsync(id, dto, actualizadoPor, ct);
    }

    private static Dictionary<string, T> Combinar<T>(IReadOnlyDictionary<string, T> baseValues, Dictionary<string, T> overrides)
    {
        var result = new Dictionary<string, T>(baseValues);
        foreach (var (key, value) in overrides)
            result[key] = value;
        return result;
    }
}
