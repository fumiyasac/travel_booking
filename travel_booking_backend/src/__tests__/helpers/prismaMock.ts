// Typed mock of PrismaClient scoped to methods used by planResolver, bookingResolver, and dataloaders.
// Call resetPrismaMocks() in beforeEach to isolate each test's call history and return values.

export const prismaMock = {
  travelPlan: {
    findMany:   jest.fn(),
    findUnique: jest.fn(),
    count:      jest.fn(),
    update:     jest.fn(),
  },
  booking: {
    create:     jest.fn(),
    findMany:   jest.fn(),
    findUnique: jest.fn(),
    update:     jest.fn(),
  },
  user: {
    findUnique: jest.fn(),
    create:     jest.fn(),
  },
  review: {
    findMany: jest.fn(),
  },
  itineraryDay: {
    findMany: jest.fn(),
  },
  $transaction: jest.fn(),
};

export function resetPrismaMocks(): void {
  (Object.values(prismaMock.travelPlan)    as jest.Mock[]).forEach((fn) => fn.mockReset());
  (Object.values(prismaMock.booking)       as jest.Mock[]).forEach((fn) => fn.mockReset());
  (Object.values(prismaMock.user)          as jest.Mock[]).forEach((fn) => fn.mockReset());
  (Object.values(prismaMock.review)        as jest.Mock[]).forEach((fn) => fn.mockReset());
  (Object.values(prismaMock.itineraryDay)  as jest.Mock[]).forEach((fn) => fn.mockReset());
  prismaMock.$transaction.mockReset();
}
