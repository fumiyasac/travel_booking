jest.mock('../../utils/auth', () => ({
  verifyToken: jest.fn(),
}));

import { Request, Response, NextFunction } from 'express';
import { authMiddleware } from '../../middleware/auth';
import { verifyToken } from '../../utils/auth';

const mockVerifyToken = verifyToken as jest.Mock;

describe('authMiddleware', () => {
  let mockReq: Partial<Request> & { headers: Record<string, string>; user?: unknown };
  let mockRes: Partial<Response>;
  let next: jest.Mock;

  beforeEach(() => {
    mockReq = { headers: {} };
    mockRes = {};
    next = jest.fn();
    mockVerifyToken.mockReset();
  });

  it('Authorization ヘッダーなし → req.user = null で next() が呼ばれること', () => {
    authMiddleware(mockReq as Request, mockRes as Response, next as NextFunction);

    expect(mockReq.user).toBeNull();
    expect(next).toHaveBeenCalledTimes(1);
    expect(mockVerifyToken).not.toHaveBeenCalled();
  });

  it('"Bearer " プレフィックスなし → req.user = null で next() が呼ばれること', () => {
    mockReq.headers.authorization = 'Token sometoken';

    authMiddleware(mockReq as Request, mockRes as Response, next as NextFunction);

    expect(mockReq.user).toBeNull();
    expect(next).toHaveBeenCalledTimes(1);
    expect(mockVerifyToken).not.toHaveBeenCalled();
  });

  it('有効なトークン → req.user に TokenPayload がセットされ next() が呼ばれること', () => {
    const payload = { userId: 'user-1', email: 'test@example.com' };
    mockVerifyToken.mockReturnValue(payload);
    mockReq.headers.authorization = 'Bearer valid-token';

    authMiddleware(mockReq as Request, mockRes as Response, next as NextFunction);

    expect(mockVerifyToken).toHaveBeenCalledWith('valid-token');
    expect(mockReq.user).toEqual(payload);
    expect(next).toHaveBeenCalledTimes(1);
  });

  it('期限切れトークン → verifyToken が例外を投げると req.user = null で next() が呼ばれること', () => {
    mockVerifyToken.mockImplementation(() => {
      throw new Error('jwt expired');
    });
    mockReq.headers.authorization = 'Bearer expired-token';

    authMiddleware(mockReq as Request, mockRes as Response, next as NextFunction);

    expect(mockReq.user).toBeNull();
    expect(next).toHaveBeenCalledTimes(1);
  });

  it('改ざんトークン → verifyToken が例外を投げると req.user = null で next() が呼ばれること', () => {
    mockVerifyToken.mockImplementation(() => {
      throw new Error('invalid signature');
    });
    mockReq.headers.authorization = 'Bearer tampered-token';

    authMiddleware(mockReq as Request, mockRes as Response, next as NextFunction);

    expect(mockReq.user).toBeNull();
    expect(next).toHaveBeenCalledTimes(1);
  });

  it('"Bearer " のみ（空トークン）→ verifyToken が呼ばれ例外時に req.user = null になること', () => {
    mockVerifyToken.mockImplementation(() => {
      throw new Error('jwt malformed');
    });
    mockReq.headers.authorization = 'Bearer ';

    authMiddleware(mockReq as Request, mockRes as Response, next as NextFunction);

    expect(mockVerifyToken).toHaveBeenCalledWith('');
    expect(mockReq.user).toBeNull();
    expect(next).toHaveBeenCalledTimes(1);
  });
});
