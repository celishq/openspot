import type { Way } from './added-files.ts'

/** Sends `file` with a request that tells how far it is, which `fetch` doesn't. */
export const send: Way = ({ url, headers }, file, hears) =>
  new Promise((resolve, reject) => {
    const request = new XMLHttpRequest()
    request.open('PUT', url)
    for (const [name, value] of Object.entries(headers)) request.setRequestHeader(name, value)
    request.upload.onprogress = ({ loaded }) => {
      if (!hears(file.size ? loaded / file.size : 1)) request.abort()
    }
    request.onload = () => (request.status < 300 ? resolve() : reject(new Error(`The storage refused it with ${request.status}.`)))
    request.onerror = () => reject(new Error('It was not sent. Check your connection. If it fails again, the storage may not take files from this page.'))
    request.onabort = () => reject(new Error('It was stopped.'))
    request.send(file)
  })
