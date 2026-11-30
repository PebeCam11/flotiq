using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.Empresa;

/// <summary>
/// Personalización de la instancia: marca, terminología, módulos activos y reglas de cobro.
/// Se expone sin autenticación para que los frontends apliquen la marca antes del login.
/// </summary>
public class ConfiguracionEmpresaDto
{
    public int     Id                   { get; set; }
    public string  Vertical             { get; set; } = "GENERICO";
    public string  NombreComercial      { get; set; } = "FLOTIQ";
    public string? RazonSocial          { get; set; }
    public string? IdentificacionFiscal { get; set; }
    public string? Eslogan              { get; set; }
    public string? LogoUrl              { get; set; }
    public string  ColorPrimario        { get; set; } = "#0B5FFF";
    public string  ColorSecundario      { get; set; } = "#0F172A";
    public string  ColorAcento          { get; set; } = "#14B8A6";
    public string? ColorTextoPrimario   { get; set; }   // null = automático (contraste)
    public string? ColorTextoSecundario { get; set; }   // null = automático (contraste)
    public string  Moneda               { get; set; } = "USD";
    public string  SimboloMoneda        { get; set; } = "$";
    public string  Locale               { get; set; } = "es-PE";
    public string  PaisMapa             { get; set; } = "pe";
    public bool    CobroPorCapacidad    { get; set; }
    public Dictionary<string, string> Terminologia { get; set; } = [];
    public Dictionary<string, bool>   Modulos      { get; set; } = [];
    public List<string>               TiposItem    { get; set; } = [];
}

public class UpdConfiguracionEmpresaDto
{
    [Required(ErrorMessage = "La vertical es obligatoria.")]
    [RegularExpression("^(GENERICO|GRUAS|MINERIA|LIMUSINAS|CARGA|MAQUINARIA)$", ErrorMessage = "La vertical no es válida.")]
    public string  Vertical             { get; set; } = "GENERICO";

    [Required(ErrorMessage = "El nombre comercial es obligatorio.")]
    [MaxLength(100, ErrorMessage = "El nombre comercial no puede superar los 100 caracteres.")]
    public string  NombreComercial      { get; set; } = string.Empty;

    [MaxLength(150, ErrorMessage = "La razón social no puede superar los 150 caracteres.")]
    public string? RazonSocial          { get; set; }

    [MaxLength(20, ErrorMessage = "La identificación fiscal no puede superar los 20 caracteres.")]
    public string? IdentificacionFiscal { get; set; }

    [MaxLength(150, ErrorMessage = "El eslogan no puede superar los 150 caracteres.")]
    public string? Eslogan              { get; set; }

    public string? LogoUrl              { get; set; }

    [RegularExpression("^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$", ErrorMessage = "El color primario debe tener formato #RRGGBB.")]
    public string  ColorPrimario        { get; set; } = "#0B5FFF";

    [RegularExpression("^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$", ErrorMessage = "El color secundario debe tener formato #RRGGBB.")]
    public string  ColorSecundario      { get; set; } = "#0F172A";

    [RegularExpression("^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$", ErrorMessage = "El color de acento debe tener formato #RRGGBB.")]
    public string  ColorAcento          { get; set; } = "#14B8A6";

    [RegularExpression("^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$", ErrorMessage = "El color de texto sobre el primario debe tener formato #RRGGBB.")]
    public string? ColorTextoPrimario   { get; set; }   // null = automático

    [RegularExpression("^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$", ErrorMessage = "El color de texto sobre el secundario debe tener formato #RRGGBB.")]
    public string? ColorTextoSecundario { get; set; }   // null = automático

    [RegularExpression("^[A-Za-z]{3}$", ErrorMessage = "La moneda debe ser un código ISO de 3 letras.")]
    public string  Moneda               { get; set; } = "USD";

    [MaxLength(5, ErrorMessage = "El símbolo de moneda no puede superar los 5 caracteres.")]
    public string  SimboloMoneda        { get; set; } = "$";

    [MaxLength(10, ErrorMessage = "El locale no puede superar los 10 caracteres.")]
    public string  Locale               { get; set; } = "es-PE";

    [RegularExpression("^[A-Za-z]{2}$", ErrorMessage = "El país del mapa debe ser un código ISO de 2 letras.")]
    public string  PaisMapa             { get; set; } = "pe";

    public bool    CobroPorCapacidad    { get; set; }
    public Dictionary<string, string> Terminologia { get; set; } = [];
    public Dictionary<string, bool>   Modulos      { get; set; } = [];
    public List<string>               TiposItem    { get; set; } = [];
}

public class EmpresaResultDto
{
    public int    Exitoso { get; set; }
    public string Mensaje { get; set; } = string.Empty;
    public int    IdNuevo { get; set; }
}
