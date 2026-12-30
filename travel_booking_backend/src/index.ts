import { ApolloServer } from '@apollo/server';
import { ApolloServerPluginLandingPageLocalDefault, ApolloServerPluginLandingPageProductionDefault } from '@apollo/server/plugin/landingPage/default';
import { expressMiddleware } from '@as-integrations/express4';
import express from 'express';
import { PrismaClient } from '@prisma/client';
import dotenv from 'dotenv';
import { typeDefs } from './graphql/typeDefs';
import { resolvers } from './graphql/resolvers';
import { healthCheck } from './middleware/healthCheck';
import { graphqlRateLimiter } from './middleware/rateLimit';
import { authMiddleware } from './middleware/auth';
import { requestLoggerPlugin } from './middleware/requestLogger';
import { createLoaders, AppLoaders } from './dataloaders';

dotenv.config();

export const prisma = new PrismaClient({
  log: process.env.NODE_ENV === 'development' ? ['query', 'error', 'warn'] : ['error'],
});

export interface Context {
  prisma: PrismaClient;
  currentUser: { id: string; email: string; name: string } | null;
  loaders: AppLoaders;
}

async function main() {
  const app = express();
  app.use(express.json());

  const server = new ApolloServer<Context>({
    typeDefs,
    resolvers,
    plugins: [
      requestLoggerPlugin,
      process.env.NODE_ENV === 'production'
        ? ApolloServerPluginLandingPageProductionDefault({ footer: false })
        : ApolloServerPluginLandingPageLocalDefault({ footer: false }),
    ],
    formatError: (formattedError, error) => {
      console.error('GraphQL Error:', error);
      return {
        message: formattedError.message,
        locations: formattedError.locations,
        path: formattedError.path,
        extensions: {
          code: formattedError.extensions?.code ?? 'INTERNAL_SERVER_ERROR',
        },
      };
    },
  });

  await server.start();

  app.get('/', (_, res) => res.redirect('/graphql'));
  app.get('/health', healthCheck);

  app.use(
    '/graphql',
    graphqlRateLimiter,
    authMiddleware,
    expressMiddleware(server, {
      context: async ({ req }): Promise<Context> => {
        const loaders = createLoaders(prisma);
        if (!req.user) return { prisma, currentUser: null, loaders };
        try {
          const user = await prisma.user.findUnique({ where: { id: req.user.userId } });
          return {
            prisma,
            currentUser: user
              ? { id: user.id, email: user.email, name: user.name }
              : null,
            loaders,
          };
        } catch {
          return { prisma, currentUser: null, loaders };
        }
      },
    }),
  );

  const port = parseInt(process.env.PORT ?? '4000', 10);
  app.listen(port, () => {
    console.log(`🚀 Travel Booking GraphQL Server ready at: http://localhost:${port}/graphql`);
    console.log(`🏥 Health check: http://localhost:${port}/health`);
    console.log(`📊 Environment: ${process.env.NODE_ENV ?? 'development'}`);
  });
}

main().catch((err) => {
  console.error('Failed to start server:', err);
  process.exit(1);
});

// Graceful shutdown — Prisma は起動中は接続を維持し、SIGTERM/SIGINT でのみ切断する
const shutdown = async (): Promise<void> => {
  await prisma.$disconnect();
  process.exit(0);
};
process.on('SIGTERM', () => { void shutdown(); });
process.on('SIGINT',  () => { void shutdown(); });
