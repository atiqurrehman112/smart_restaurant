import { httpsCallable, httpsCallableFromURL } from 'firebase/functions';

export async function invoke(functions, name, data) {
  const call = process.env.TEST_HTTP === '1'
    ? httpsCallableFromURL(functions, 'http://127.0.0.1:5051/v1/' + name)
    : httpsCallable(functions,name);
  return (await call(data)).data;
}
