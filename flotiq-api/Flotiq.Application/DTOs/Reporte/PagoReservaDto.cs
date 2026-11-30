namespace Flotiq.Application.DTOs.Reporte;

/// <summary>Datos del pago de un servicio (fn_PagoReserva).</summary>
public class PagoReservaDto
{
    public int       IdReserva         { get; set; }
    public string    EstadoOperacion   { get; set; } = string.Empty;
    public bool      Pagado            { get; set; }
    public DateTime? FechaPago         { get; set; }
    public string?   ReferenciaPago    { get; set; }
    public string?   PagoRegistradoPor { get; set; }
    public string?   RolPago           { get; set; }   // CLIENTE | ADMINISTRADOR
    public string?   EstadoDevolucion          { get; set; }   // SOLICITADA | APROBADA | RECHAZADA
    public string?   MotivoDevolucion          { get; set; }
    public DateTime? FechaSolicitudDevolucion  { get; set; }
    public string?   ObservacionDevolucion     { get; set; }
    public DateTime? FechaResolucionDevolucion { get; set; }
    public bool      PuedeSolicitarDevolucion  { get; set; }
}
