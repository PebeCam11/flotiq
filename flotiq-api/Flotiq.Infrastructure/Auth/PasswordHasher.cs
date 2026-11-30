using System.Security.Cryptography;
using System.Text;

namespace Flotiq.Infrastructure.Auth;

/// <summary>
/// Hash de contraseñas compatible con ROMO (MD5 representado como GUID en mayúsculas).
/// Todo alta, edición y login debe pasar por aquí. Ver docs/tecnico/hoja-de-ruta.md para migrar a un hash moderno.
/// </summary>
public static class PasswordHasher
{
    public static string Hash(string input)
    {
        var hashBytes = MD5.HashData(Encoding.UTF8.GetBytes(input));
        return new Guid(hashBytes).ToString().ToUpper();
    }

    /// <summary>Para ediciones: vacío significa "conservar la contraseña actual".</summary>
    public static string HashOrEmpty(string? input)
        => string.IsNullOrWhiteSpace(input) ? string.Empty : Hash(input);
}
