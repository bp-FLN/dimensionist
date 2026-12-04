const screenPreview = document.querySelector("#screen");
const readout = document.querySelector("#readout");
const sizeInputs = document.querySelectorAll('input[name="size"]');

function selectSize(input) {
  const width = Number(input.value);
  const height = width * 9 / 16;
  screenPreview.style.setProperty("--zoom", 1920 / width);
  readout.textContent = `2× rendering · ${width * 2} × ${height * 2} pixels`;
}

for (const input of sizeInputs) {
  input.addEventListener("change", () => selectSize(input));
  if (input.checked) selectSize(input);
}
