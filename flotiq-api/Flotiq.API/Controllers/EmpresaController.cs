using System.Security.Claims;
using Flotiq.Application.DTOs.Empresa;
using Flotiq.Application.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http.Timeouts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Flotiq.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class EmpresaController : ControllerBase
{
    private readonly EmpresaService _empresaService;

    public EmpresaController(EmpresaService empresaService)
    {
        _empresaService = empresaService;
    }

    /// <summary>Marca, terminología y módulos de la instancia. Público: se usa antes del login.</summary>
    [AllowAnonymous]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet("configuracion")]
    public async Task<IActionResult> ObtenerConfiguracion(CancellationToken ct)
        => Ok(await _empresaService.ObtenerConfiguracionAsync(ct));

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("configuracion/{id:int}")]
    public async Task<IActionResult> ActualizarConfiguracion(int id, [FromBody] UpdConfiguracionEmpresaDto dto, CancellationToken ct)
    {
        var actualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (actualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });
        if (id <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id de la configuración no es válido." });

        var result = await _empresaService.ActualizarConfiguracionAsync(id, dto, actualizadoPor, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }
}
