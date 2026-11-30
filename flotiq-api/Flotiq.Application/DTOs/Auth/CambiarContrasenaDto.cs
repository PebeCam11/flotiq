using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.Auth;

public class CambiarContrasenaDto
{
    [Required(ErrorMessage = "La contraseña actual es obligatoria.")]
    [MaxLength(100, ErrorMessage = "La contraseña actual no puede superar los 100 caracteres.")]
    public string ContrasenaActual { get; set; } = string.Empty;

    [Required(ErrorMessage = "La nueva contraseña es obligatoria.")]
    [MinLength(8,   ErrorMessage = "La nueva contraseña debe tener al menos 8 caracteres.")]
    [MaxLength(100, ErrorMessage = "La nueva contraseña no puede superar los 100 caracteres.")]
    [RegularExpression(@"^(?=.*\p{L})(?=.*\d).+$",
        ErrorMessage = "La nueva contraseña debe contener al menos una letra y un número.")]
    public string ContrasenaNueva { get; set; } = string.Empty;
}

public class CambiarContrasenaResultDto
{
    public int    Exitoso { get; set; }
    public string Mensaje { get; set; } = string.Empty;
}
