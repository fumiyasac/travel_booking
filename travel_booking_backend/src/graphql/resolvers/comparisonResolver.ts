import { GraphQLError } from 'graphql';
import { Context } from '../../index';
import { formatPlan } from './planResolver';

const MAX_COMPARE_PLANS = 4;

export const comparisonResolvers = {
  Query: {
    comparePlans: async (
      _: unknown,
      args: { ids: string[] },
      { loaders }: Context,
    ) => {
      if (args.ids.length === 0) {
        throw new GraphQLError('少なくとも1つのプランIDを指定してください', {
          extensions: { code: 'BAD_USER_INPUT' },
        });
      }
      if (args.ids.length > MAX_COMPARE_PLANS) {
        throw new GraphQLError(`比較できるプランは最大${MAX_COMPARE_PLANS}件です`, {
          extensions: { code: 'BAD_USER_INPUT' },
        });
      }

      const results = await loaders.planLoader.loadMany(args.ids);
      return results
        .filter(
          (p): p is NonNullable<typeof p> => p !== null && !(p instanceof Error),
        )
        .map(formatPlan);
    },
  },
};
