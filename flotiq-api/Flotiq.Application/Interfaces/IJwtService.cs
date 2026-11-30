using Flotiq.Domain.Entities;

namespace Flotiq.Application.Interfaces;

public interface IJwtService
{
    (string Token, DateTime ExpiresAt) GenerarToken(Usuario usuario);
}
