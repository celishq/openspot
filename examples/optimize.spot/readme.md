Shrinks a picture so it sends and uploads faster, and leaves no file behind.

- **Optimize a copied picture.** To make it smaller, copy it, open the panel, press Tab, and choose **Optimize**. The smaller picture replaces it on the clipboard.
- **Optimize a picture file.** To shrink a file, hand it to the panel, press Tab, and choose **Optimize**. The smaller picture goes to the clipboard, and the file stays as it was.
- **Optimize in another spot.** To shrink each picture a spot makes, bind Optimize and pipe the picture through `openspot run <binding>.optimize`.

A picture over 2048 pixels on a side shrinks to that size. An opaque picture becomes a JPEG, and one with see-through parts stays a PNG. It reads only the picture you give it, writes no file, and sends nothing over the network.
