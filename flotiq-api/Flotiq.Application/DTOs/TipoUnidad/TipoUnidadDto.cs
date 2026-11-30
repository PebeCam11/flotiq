using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.TipoUnidad;

/// <summary>Definición de un campo personalizado de las unidades de un tipo.</summary>
public class AtributoEsquemaDto
{
    [Required(ErrorMessage = "La clave del atributo es obligatoria.")]
    [RegularExpression("^[a-zA-Z][a-zA-Z0-9_]{0,39}$", ErrorMessage = "La clave del atributo solo admite letras, números y guion bajo.")]
    public string Clave     { get; set; } = string.Empty;

    [Required(ErrorMessage = "La etiqueta del atributo es obligatoria.")]
    public string Etiqueta  { get; set; } = string.Empty;

    [RegularExpression("^(text|number|boolean|date)$", ErrorMessage = "El tipo de atributo debe ser text, number, boolean o date.")]
    public string Tipo      { get; set; } = "text";

    public bool   Requerido { get; set; }
}

public class TipoUnidadDto
{
    public int     Id                 { get; set; }
    public string  Nombre             { get; set; } = string.Empty;
    public string? Descripcion        { get; set; }
    public string  Icono              { get; set; } = "truck";
    public string  UnidadCapacidad    { get; set; } = "unidades";
    public short   CapacidadMaxima    { get; set; }
    public List<AtributoEsquemaDto> EsquemaAtributos { get; set; } = [];
    public string  Estado             { get; set; } = string.Empty;
    public int     TotalUnidades      { get; set; }
    public int     UnidadesOperativas { get; set; }
}

public class GuardarTipoUnidadDto
{
    public int     Id              { get; set; }  // 0 = crear; se asigna desde la ruta al editar

    [Required(ErrorMessage = "El nombre del tipo de unidad es obligatorio.")]
    [MaxLength(60, ErrorMessage = "El nombre no puede superar los 60 caracteres.")]
    public string  Nombre          { get; set; } = string.Empty;

    [MaxLength(200, ErrorMessage = "La descripción no puede superar los 200 caracteres.")]
    public string? Descripcion     { get; set; }

    [MaxLength(40, ErrorMessage = "El ícono no puede superar los 40 caracteres.")]
    public string  Icono           { get; set; } = "truck";

    [Required(ErrorMessage = "La unidad de capacidad es obligatoria (ej. toneladas, pasajeros).")]
    [MaxLength(30, ErrorMessage = "La unidad de capacidad no puede superar los 30 caracteres.")]
    public string  UnidadCapacidad { get; set; } = string.Empty;

    [Range(1, short.MaxValue, ErrorMessage = "La capacidad máxima debe ser mayor o igual a 1.")]
    public short   CapacidadMaxima { get; set; } = 1;

    public List<AtributoEsquemaDto> EsquemaAtributos { get; set; } = [];

    public int     UsuarioId       { get; set; }  // se asigna desde el JWT en el controller
}

public class UpdEstadoTipoUnidadDto
{
    [Required(ErrorMessage = "El nuevo estado es obligatorio.")]
    [RegularExpression("^(ACTIVO|INACTIVO)$", ErrorMessage = "El estado debe ser ACTIVO o INACTIVO.")]
    public string NuevoEstado { get; set; } = string.Empty;
}

public class TipoUnidadResultDto
{
    public int    Exitoso { get; set; }
    public string Mensaje { get; set; } = string.Empty;
    public int    IdNuevo { get; set; }
}
