import { Suspense } from "react";

import { SignUpForm } from "./form";

export default function SignUpPage() {
	return (
		<div className="flex h-full grow items-center justify-center">
			<Suspense>
				<SignUpForm />
			</Suspense>
		</div>
	);
}
