const { test, expect } = require("@playwright/test");

const partnerRoutes = [
  "/community-partners/",
  "/community-partners/apply/",
  "/community-partners/portal/",
  "/community-partners/admin/",
];

for (const route of partnerRoutes) {
  test("Community Partners page renders: " + route, async ({ page }) => {
    const errors = [];
    page.on("pageerror", error => errors.push(error.message));
    const response = await page.goto(route);
    expect(response && response.ok()).toBeTruthy();
    await expect(page.locator("main#main")).toBeVisible();
    await expect(page.locator("main h1")).toHaveCount(1);
    await expect(page).toHaveTitle(/Tacoma Nights/i);
    await expect(page.locator("iframe:not([title]),img:not([alt])")).toHaveCount(0);
    expect(errors).toEqual([]);
  });
}

test("Community Partners landing page links to applications and partner portal", async ({ page }) => {
  await page.goto("/community-partners/");
  await expect(page.getByRole("link", { name: /apply/i }).first()).toHaveAttribute("href", /apply/);
  await expect(page.getByRole("link", { name: /partner portal/i }).first()).toHaveAttribute("href", /portal/);
});

test("Community Partners application requires organization and contact details", async ({ page }) => {
  await page.goto("/community-partners/apply/");
  const form = page.locator("#cp-application");
  await expect(form).toBeVisible();
  for (const name of ["organization_name", "category", "contact_name", "contact_email", "mission", "partnership_goals"]) {
    await expect(form.locator('[name="' + name + '"]')).toHaveAttribute("required", "");
  }
});

test("Partner portal exposes secure sign-in and self-service profile controls", async ({ page }) => {
  await page.goto("/community-partners/portal/");
  await expect(page.locator("#cp-login")).toBeVisible();
  await expect(page.locator("#cp-profile-form")).toHaveCount(1);
  await expect(page.locator("#cp-notifications")).toHaveCount(1);
  await expect(page.locator("#cp-story-form input[name=media]")).toHaveAttribute("type", "file");
});

test("Partner administration exposes invitation controls", async ({ page }) => {
  await page.goto("/community-partners/admin/");
  await expect(page.locator("#cp-admin-signin")).toBeVisible();
  await expect(page.locator("#cp-invite-form")).toHaveCount(1);
  await expect(page.locator("#cp-invite-form input[name=email]")).toHaveAttribute("type", "email");
});

for (const width of [390, 768, 1280]) {
  test("Community Partners landing page has no horizontal overflow at " + width + "px", async ({ page }) => {
    await page.setViewportSize({ width, height: 900 });
    await page.goto("/community-partners/");
    const dimensions = await page.evaluate(() => ({
      viewport: document.documentElement.clientWidth,
      content: document.documentElement.scrollWidth,
    }));
    expect(dimensions.content).toBeLessThanOrEqual(dimensions.viewport + 1);
  });
}
