import { createServer } from 'node:http';

if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8086' ||
    process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9098' ||
    process.env.GCLOUD_PROJECT !== 'demo-smart-restaurant-tests') throw Error('Isolated suite required.');
process.env.NODE_ENV = 'test';
process.env.API_MODE = 'local';
const {default: app} = await import('../functions/app.js');
const server = createServer(app).listen(5051, '127.0.0.1', () => process.send?.('ready'));
process.once('disconnect', () => server.close(() => process.exit(0)));
