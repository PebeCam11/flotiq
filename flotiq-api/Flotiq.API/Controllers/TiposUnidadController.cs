using System.Security.Claims;
using Flotiq.Application.DTOs.TipoUnidad;
using Flotiq.Application.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http.Timeouts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Flotiq.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class TiposUnidadController : ControllerBase
{
    private readonly TipoUnidadService _tipoUnidadService;

    public TiposUnidadController(TipoUnidadService tipoUnidadService)
    {
        _tipoUnidadService = tipoUnidadService;
    }

    [Authorize(Roles = "ADMINISTRADOR,STAFF,CLIENTE,OPERADOR")]
    [EnableRateLimiting("lectura")]
    [RequestTimeout("corto")]
    [HttpGet]
    public async Task<IActionResult> Listar([FromQuery] string? estado, CancellationToken ct)
        => Ok(await _tipoUnidadService.ListarAsync(estado, ct));

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPost]
    public async Task<IActionResult> Crear([FromBody] GuardarTipoUnidadDto dto, CancellationToken ct)
    {
        dto.Id        = 0;
        dto.UsuarioId = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.UsuarioId == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _tipoUnidadService.GuardarAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPut("{id:int}")]
    public async Task<IActionResult> Editar(int id, [FromBody] GuardarTipoUnidadDto dto, CancellationToken ct)
    {
        if (id <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id del tipo de unidad no es válido." });
        dto.Id        = id;
        dto.UsuarioId = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (dto.UsuarioId == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _tipoUnidadService.GuardarAsync(dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }

    [Authorize(Roles = "ADMINISTRADOR")]
    [EnableRateLimiting("escritura")]
    [RequestTimeout("corto")]
    [HttpPatch("{id:int}/estado")]
    public async Task<IActionResult> ActualizarEstado(int id, [FromBody] UpdEstadoTipoUnidadDto dto, CancellationToken ct)
    {
        if (id <= 0) return BadRequest(new { exitoso = 0, mensaje = "El id del tipo de unidad no es válido." });
        var actualizadoPor = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "0");
        if (actualizadoPor == 0) return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _tipoUnidadService.ActualizarEstadoAsync(id, dto.NuevoEstado, actualizadoPor, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);

        return Ok(result);
    }
}
