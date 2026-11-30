using System.Security.Claims;
using Flotiq.Application.DTOs.Reporte;
using Flotiq.Application.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http.Timeouts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Flotiq.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class ReportesController : ControllerBase
{
    private readonly ReporteService _reporteService;

    public ReportesController(ReporteService reporteService)
    {
        _reporteService = reporteService;
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("largo")]
    [HttpGet]
    public async Task<IActionResult> ListarReportes(
        [FromQuery] int?    id,
        [FromQuery] int?    idCliente,
        [FromQuery] string? fechaDesde,
        [FromQuery] string? fechaHasta,
        [FromQuery] string? estadoOperacion,
        [FromQuery] string? estadoAdministrativo,
        [FromQuery] string? codigo,
        [FromQuery] string? empresa,
        [FromQuery] int?    pagina,
        [FromQuery] int?    tamano,
        [FromQuery] string? estadoDevolucion,
        CancellationToken   ct)
    {
        var result = await _reporteService.ListarReportesAsync(
            id, idCliente, fechaDesde, fechaHasta, estadoOperacion, estadoAdministrativo, codigo, empresa, pagina, tamano, estadoDevolucion, ct);

        return result.Total == 0 ? NoContent() : Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("{idReserva:int}/estado-administrativo")]
    public async Task<IActionResult> UpdEstadoAdministrativo(
        int idReserva,
        [FromBody] UpdEstadoAdministrativoDto dto,
        CancellationToken ct)
    {
        dto.IdReserva      = idReserva;
        dto.ActualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");

        var result = await _reporteService.UpdEstadoAdministrativoAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    /// <summary>Marca un servicio finalizado como pagado / no pagado. El cliente solo puede marcar sus servicios como pagados.</summary>
    [Authorize(Roles = "CLIENTE,ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("{idReserva:int}/pago")]
    public async Task<IActionResult> RegistrarPago(int idReserva, [FromBody] RegistrarPagoDto dto, CancellationToken ct)
    {
        if (idReserva <= 0)
            return BadRequest(new { exitoso = 0, mensaje = "El id del servicio no es válido." });

        dto.IdReserva = idReserva;
        dto.UsuarioId = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        dto.Rol       = User.FindFirstValue(ClaimTypes.Role) ?? "";
        dto.IdCliente = null;
        if (dto.Rol == "CLIENTE")
        {
            if (!int.TryParse(User.FindFirstValue("IdCliente"), out var idCliente)) return Forbid();
            dto.IdCliente = idCliente;   // el cliente solo opera sobre sus propios servicios
        }

        var result = await _reporteService.RegistrarPagoAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    [Authorize(Roles = "CLIENTE,ADMINISTRADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet("{idReserva:int}/pago")]
    public async Task<IActionResult> ObtenerPago(int idReserva, CancellationToken ct)
    {
        int? idCliente = null;
        if (User.IsInRole("CLIENTE"))
        {
            if (!int.TryParse(User.FindFirstValue("IdCliente"), out var id)) return Forbid();
            idCliente = id;
        }

        var pago = await _reporteService.ObtenerPagoAsync(idReserva, idCliente, ct);
        return pago is null ? NotFound(new { exitoso = 0, mensaje = "El servicio no existe." }) : Ok(pago);
    }

    /// <summary>El cliente solicita la devolución de un servicio pagado que fue cancelado o venció sin completarse.</summary>
    [Authorize(Roles = "CLIENTE")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPost("{idReserva:int}/devolucion")]
    public async Task<IActionResult> SolicitarDevolucion(int idReserva, [FromBody] SolicitarDevolucionDto dto, CancellationToken ct)
    {
        if (!int.TryParse(User.FindFirstValue("IdCliente"), out var idCliente)) return Forbid();
        dto.IdReserva = idReserva;
        dto.IdCliente = idCliente;   // solo sobre sus propios servicios
        dto.UsuarioId = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");

        var result = await _reporteService.SolicitarDevolucionAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }

    /// <summary>El administrador aprueba (servicio cancelado + pago devuelto) o rechaza una devolución.</summary>
    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("{idReserva:int}/devolucion")]
    public async Task<IActionResult> ResolverDevolucion(int idReserva, [FromBody] ResolverDevolucionDto dto, CancellationToken ct)
    {
        dto.IdReserva = idReserva;
        dto.UsuarioId = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");

        var result = await _reporteService.ResolverDevolucionAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }
}
