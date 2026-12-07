/**
 * Who is asking.
 *
 * The Flutter app signs the user in against its own auth endpoints, and this
 * service trusts the user id that auth layer passes in the `x-user-id` header.
 * Replace this file with the team's JWT middleware when the auth endpoints are
 * ready: everything downstream only needs `req.userId`.
 *
 * Until then, an id the database has never seen gets a User document on first
 * sight (ensureUser in mongoRepository.js), so every visitor has their own
 * chats and their own daily counter.
 */

const HEX24 = /^[0-9a-f]{24}$/i;

export function createAuthMiddleware(repo) {
  return async function requireUserId(req, res, next) {
    try {
      const userId = String(req.get('x-user-id') ?? '').trim();
      if (!HEX24.test(userId)) {
        res.status(401).json({
          error: 'missing_user_id',
          message: 'Send the signed-in user id in the x-user-id header (24-character hex, the User.userId).',
        });
        return;
      }

      req.userId = userId.toLowerCase();

      if (repo.mode === 'mongo') {
        const user = (await repo.findUser(req.userId)) ?? (await repo.ensureUser(req.userId));
        if (!user) {
          res.status(401).json({ error: 'unknown_user', message: 'No User document with that id.' });
          return;
        }
        req.user = user;
      }

      next();
    } catch (error) {
      next(error);
    }
  };
}
