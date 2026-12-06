import { planResolvers } from './planResolver';
import { bookingResolvers } from './bookingResolver';
import { authResolvers } from './authResolver';
import { comparisonResolvers } from './comparisonResolver';

export const resolvers = {
  Query: {
    ...planResolvers.Query,
    ...bookingResolvers.Query,
    ...comparisonResolvers.Query,
  },
  Mutation: {
    ...bookingResolvers.Mutation,
    ...authResolvers.Mutation,
  },
  TravelPlan: planResolvers.TravelPlan,
  Booking: bookingResolvers.Booking,
};
