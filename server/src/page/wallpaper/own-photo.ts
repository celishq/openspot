/** The longest side of a photo that the browser keeps, in pixels, and how well it is drawn, so it fits in what a browser keeps for a page. */
const SIDE = 2560
const QUALITY = 0.8

/** The photo of the file `file` as the address of a picture that holds it whole; it never leaves the browser. */
export async function photoOf(file: File): Promise<string> {
  const picture = await createImageBitmap(file).catch(() => {
    throw new Error("This browser can't read that picture. Try a JPEG or a PNG.")
  })
  const scale = Math.min(1, SIDE / Math.max(picture.width, picture.height))
  const canvas = document.createElement('canvas')
  canvas.width = Math.round(picture.width * scale)
  canvas.height = Math.round(picture.height * scale)
  canvas.getContext('2d')?.drawImage(picture, 0, 0, canvas.width, canvas.height)
  picture.close()
  return canvas.toDataURL('image/jpeg', QUALITY)
}
