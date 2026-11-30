using System.ComponentModel.DataAnnotations;

namespace Flotiq.Application.DTOs.Reporte;

/// <summary>Marca un servicio finalizado como pagado / no pagado (sp_RegistrarPago).</summary>
public class RegistrarPagoDto
{
    public bool Pagado { get; set; } = true;

    [MaxLength(100, ErrorMessage = "La referencia del pago no puede superar los 100 caracteres.")]
    public string? Referencia { get; set; }   // N.º de operación / comprobante (opcional)

    // Se asignan en el controller desde el JWT
    public int     IdReserva { get; set; }
    public int?    IdCliente { get; set; }   // null = administrador
    public int     UsuarioId { get; set; }
    public string  Rol       { get; set; } = string.Empty;
}
