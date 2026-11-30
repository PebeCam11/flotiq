namespace Flotiq.Application.DTOs.Reporte;

public class ReportePagedDto
{
    public long                    Total       { get; set; }
    public long                    Finalizados { get; set; }
    public long                    Cancelados  { get; set; }
    public decimal                 MontoTotal  { get; set; }
    public long                    Pendientes  { get; set; }   // finalizados no pagados
    public long                    Pagados     { get; set; }
    public long                    DevolucionesPendientes { get; set; }   // solicitudes por resolver
    public IEnumerable<ReporteDto> Datos       { get; set; } = [];
}
