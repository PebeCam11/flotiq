using System.Security.Claims;
using Flotiq.Application.DTOs.Auth;
using Flotiq.Application.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http.Timeouts;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Flotiq.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class AuthController : ControllerBase
{
    private readonly AuthService _authService;

    public AuthController(AuthService authService)
    {
        _authService = authService;
    }

    [AllowAnonymous]
    [EnableRateLimiting("login")]
    [RequestTimeout("corto")]
    [HttpPost("login")]
    public async Task<IActionResult> Login([FromBody] LoginRequestDto request, CancellationToken ct)
    {
        var (response, mensaje) = await _authService.LoginAsync(request, ct);

        if (response is null)
            return Unauthorized(new { mensaje });

        return Ok(response);
    }

    [Authorize]
    [EnableRateLimiting("login")]
    [RequestTimeout("corto")]
    [HttpPut("cambiar-contrasena")]
    public async Task<IActionResult> CambiarContrasena([FromBody] CambiarContrasenaDto dto, CancellationToken ct)
    {
        var idUsuario = int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 0;
        if (idUsuario == 0)
            return Unauthorized(new { exitoso = 0, mensaje = "No se pudo identificar al usuario autenticado." });

        var result = await _authService.CambiarContrasenaAsync(idUsuario, dto, ct);

        if (result.Exitoso == 0) return Conflict(result);
        if (result.Exitoso == 2) return Accepted(result);
        return Ok(result);
    }
}
