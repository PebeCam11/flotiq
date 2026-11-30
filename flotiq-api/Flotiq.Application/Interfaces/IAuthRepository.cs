using Flotiq.Application.DTOs.Auth;
using Flotiq.Domain.Entities;

namespace Flotiq.Application.Interfaces;

public interface IAuthRepository
{
    Task<(Usuario? Usuario, string Mensaje)> LoginAsync(string identificador, string contrasena, CancellationToken ct = default);
    Task<CambiarContrasenaResultDto> CambiarContrasenaAsync(int idUsuario, string contrasenaActual, string contrasenaNueva, CancellationToken ct = default);
}
